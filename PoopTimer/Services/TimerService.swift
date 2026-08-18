import Foundation
import Observation
import SwiftData

/// 计时状态机。已完成:工作时段截断、下班自动停止、恢复补算(M2)、结果卡片与历史(M3)、收益(M4)、
/// 本地通知(M5)、运动检测自动停止(M6)、数据修正(M7,见 RecordEditSheet)。
enum PoopTimerState: Equatable {
    case idle
    case running(startDate: Date)
}

/// 停止计时后的结果(文档 2.4),用于结果卡片弹窗。
struct StopResult: Identifiable, Equatable {
    let id = UUID()
    let startDate: Date
    let endDate: Date
    /// 实际/带薪时长(秒,精确到秒显示)。
    let actualDuration: TimeInterval
    let effectiveDuration: TimeInterval
    /// 对比基线的有效带薪时长(秒),nil 表示「今日首拉」(当天此前没有任何记录)。
    let previousEffectiveDuration: TimeInterval?
    /// 本次收益(元)。收益按分钟计算,秒数不计入;超时记录为 0。
    let earnings: Double
    /// 是否超过 60 分钟上限:true 时不计入统计与收益(记录仍保留在历史中)。
    let isExcludedFromStats: Bool
}

@MainActor
@Observable
final class TimerService {
    // MARK: - 常量

    /// 误触保护:实际时长少于该值的记录视为误操作(如快速连点开拉/结束),不保存。
    static let minimumRecordDuration: TimeInterval = 5

    /// 时长上限:实际时长超过 60 分钟的记录保留但标记「超时不计入」,
    /// 统计总时长、带薪收益、与上次对比均排除(典型场景:忘记点结束)。
    static let maximumRecordDuration: TimeInterval = 60 * 60

    // MARK: - 对外状态(供视图观察)

    private(set) var state: PoopTimerState = .idle

    /// 已用时间(秒)。
    /// 注意:始终用「当前时间 - 开始时间」计算,而不是累加定时器次数,
    /// 这样 App 被挂起、定时器漏跳后,恢复前台时显示依然准确。
    private(set) var elapsed: TimeInterval = 0

    /// 最近一次成功保存的记录时长(秒),主页展示用。
    private(set) var lastSavedActualDuration: TimeInterval?
    private(set) var lastSavedEffectiveDuration: TimeInterval?

    /// 最近一次停止的结果(用于结果卡片弹窗)。由 @Bindable 绑定 sheet,关闭时置 nil。
    var lastResult: StopResult?

    /// 最近一次因时长过短被丢弃的提示文案,nil 表示无。
    private(set) var lastDiscardNotice: String?

    /// 最近一次保存失败的提示文案,nil 表示无。
    private(set) var lastErrorNotice: String?

    // MARK: - 私有

    private var ticker: Timer?
    private let modelContext: ModelContext
    private let defaults = UserDefaults.standard
    /// 工作时段缓存。设置页增删时段后调用 refreshSchedules() 刷新。
    private var workSchedules: [WorkSchedule] = []

    /// 通知服务,由 App 装配(NotificationService 侧是 weak 引用,无循环引用)。
    var notificationService: NotificationService?
    /// 运动检测服务:计时中监测起身行走,自动停止。
    let motionService = MotionService()

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        // 必须先装配回调再恢复:恢复流程可能立即触发运动补算停止。
        motionService.onWalkThresholdReached = { [weak self] in
            self?.stop()
        }
        recoverIfNeeded()
    }

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    /// 当前是否处于工作时段内(用于主页提示)。
    var isInWorkHours: Bool {
        WorkTimeCalculator.isInWorkHours(Date(), schedules: workSchedules)
    }

    /// 每日工作总分钟数 = 所有工作时段时长之和(用于收益计算,文档 2.7)。
    /// 先合并重叠时段再求和,防止历史重叠数据抬高时薪分母。
    var dailyWorkMinutes: Int {
        WorkTimeCalculator.mergeSlots(workSchedules).reduce(0) { $0 + ($1.end - $1.start) }
    }

    // MARK: - 工作时段

    /// 重新从数据库读取工作时段。设置页增删时段后调用。
    func refreshSchedules() {
        let descriptor = FetchDescriptor<WorkSchedule>(sortBy: [SortDescriptor(\.startMinutes)])
        workSchedules = (try? modelContext.fetch(descriptor)) ?? []
    }

    // MARK: - 开始 / 停止

    func start() {
        guard !isRunning else { return }
        refreshSchedules()
        lastDiscardNotice = nil
        lastErrorNotice = nil
        let startDate = Date()
        state = .running(startDate: startDate)
        // 持久化:App 被杀后靠这个字段恢复(见 recoverIfNeeded)。
        defaults.set(startDate.timeIntervalSince1970, forKey: AppStorageKeys.activeTimerStartTimestamp)
        startTicker()
        // 通知:取消今天剩余整点提醒,安排超时提醒;运动检测:开始监测起身行走。
        notificationService?.cancelTodayReminders()
        Task { await notificationService?.scheduleTimeoutReminder() }
        motionService.startMonitoring()
    }

    func stop() {
        guard case .running(let startDate) = state else { return }
        refreshSchedules() // 停止时重新读取,防止设置被改后算旧账
        let endDate = Date()
        let actual = endDate.timeIntervalSince(startDate)
        // 误触保护:快速连点开拉/结束不生成记录
        guard actual >= Self.minimumRecordDuration else {
            discardTooShort()
            return
        }
        // 超过 60 分钟:保存但标记「不计入统计与收益」
        let isExcluded = actual > Self.maximumRecordDuration
        let effective = WorkTimeCalculator.effectiveDuration(from: startDate, to: endDate, schedules: workSchedules)
        saveRecord(startDate: startDate, endDate: endDate, actual: actual, effective: effective, isExcluded: isExcluded)
        teardown()
    }

    /// 时长过短:清理全部状态并提示,不保存记录。
    private func discardTooShort() {
        teardown()
        lastDiscardNotice = "时长不足 \(Int(Self.minimumRecordDuration)) 秒,本次未记录"
    }

    // MARK: - 恢复(文档 7.3)

    private func recoverIfNeeded() {
        refreshSchedules()
        let timestamp = defaults.double(forKey: AppStorageKeys.activeTimerStartTimestamp)
        guard timestamp > 0 else { return }
        let startDate = Date(timeIntervalSince1970: timestamp)
        let now = Date()
        let calendar = Calendar.current

        if calendar.isDate(startDate, inSameDayAs: now) {
            // 同一天:已过最后下班时间则补算停止,否则原样恢复计时。
            // 补算的 endDate 取「当天最后下班时间」而非 now,与前台自动停止口径一致:
            // 同样的行为不能因为 App 被杀、重开得晚,就多算几小时甚至被标记超时。
            if let maxEnd = WorkTimeCalculator.maxEndDate(onDay: now, schedules: workSchedules),
               startDate < maxEnd, now > maxEnd {
                finalizeRecovered(startDate: startDate, endDate: maxEnd)
            } else {
                state = .running(startDate: startDate)
                startTicker()
                // 恢复计时后立即查最近活动状态:若正在步行则补算停止(文档 7.2.3)。
                motionService.checkOnForeground()
            }
        } else {
            // 跨天(极端情况):结束时间按开始日期当天最后下班时间计算。
            if let maxEnd = WorkTimeCalculator.maxEndDate(onDay: startDate, schedules: workSchedules) {
                finalizeRecovered(startDate: startDate, endDate: maxEnd)
            } else {
                // 开始当天没有任何工作时段,无法确定结束时间,按 0 时长结算,
                // 避免出现「拉了几天」的荒谬记录。
                finalizeRecovered(startDate: startDate, endDate: startDate)
            }
        }
    }

    /// 恢复场景的补算结算:保存记录并清理状态(此时 ticker 尚未启动,teardown 内 invalidate 为无害空操作)。
    private func finalizeRecovered(startDate: Date, endDate: Date) {
        let actual = max(0, endDate.timeIntervalSince(startDate))
        // 补算结果过短(如跨天无时段结算的 0 时长)同样按误触处理,不落库
        guard actual >= Self.minimumRecordDuration else {
            discardTooShort()
            return
        }
        // 补算结果超时同样标记「不计入」
        let isExcluded = actual > Self.maximumRecordDuration
        let effective = WorkTimeCalculator.effectiveDuration(from: startDate, to: endDate, schedules: workSchedules)
        saveRecord(startDate: startDate, endDate: endDate, actual: actual, effective: effective, isExcluded: isExcluded)
        teardown()
    }

    // MARK: - 内部

    private func startTicker() {
        ticker?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        // 加入 .common 模式:页面滚动(.tracking 模式)时计时照常跳动,
        // 下班自动停止等依赖 tick 的逻辑也不会因滚动而延迟触发。
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        tick() // 立即刷新一次,避免等 1 秒才显示
    }

    private func tick() {
        guard case .running(let startDate) = state else { return }
        // 每秒刷新运动权限状态:首次授权的系统弹窗结束后,提示能在 1 秒内自愈(查询极廉价)。
        motionService.refreshAuthorization()
        let now = Date()
        // 钳制为 0:用户手动回拨系统时间/跨时区时,避免出现负的已用时间。
        elapsed = max(0, now.timeIntervalSince(startDate))

        // 下班自动停止(文档 2.3.3):开始于工作时段内、跨越当天最后下班时间 → 自动停止。
        // 注意:仅跨「当天最大下班时间」才停,跨午休(如 11:25 开、13:10 停)不会在 11:30 被误停。
        // 仅 App 前台时有效;App 被杀的场景由 recoverIfNeeded 补算。
        let calendar = Calendar.current
        if calendar.isDate(startDate, inSameDayAs: now),
           let maxEnd = WorkTimeCalculator.maxEndDate(onDay: now, schedules: workSchedules),
           startDate < maxEnd, now >= maxEnd {
            stop()
        }
    }

    private func teardown() {
        ticker?.invalidate()
        ticker = nil
        defaults.removeObject(forKey: AppStorageKeys.activeTimerStartTimestamp)
        state = .idle
        elapsed = 0
        // 通知:取消超时提醒;当天已拉过,取消剩余整点提醒。
        notificationService?.cancelTimeoutReminder()
        notificationService?.cancelTodayReminders()
        // 运动检测停止。
        motionService.stopMonitoring()
    }

    private func saveRecord(startDate: Date, endDate: Date, actual: TimeInterval, effective: TimeInterval, isExcluded: Bool) {
        let previousEffective = previousEffectiveDuration(before: startDate)
        let record = PoopRecord(
            startDate: startDate,
            endDate: endDate,
            actualDuration: actual,
            effectiveDuration: effective,
            isOvertimeExcluded: isExcluded
        )
        modelContext.insert(record)
        do {
            try modelContext.save()
            lastSavedActualDuration = actual
            lastSavedEffectiveDuration = effective
            // 结果卡片数据:收益按当前月薪与工作时段实时计算(不入库,月薪改了历史收益也跟着变);
            // 超时记录的收益为 0,不计入统计。
            let salary = defaults.double(forKey: AppStorageKeys.monthlySalary)
            let earnings = isExcluded ? 0 : EarningsService.earnings(
                effectiveDuration: effective,
                monthlySalary: salary,
                dailyWorkMinutes: dailyWorkMinutes
            )
            lastResult = StopResult(
                startDate: startDate,
                endDate: endDate,
                actualDuration: actual,
                effectiveDuration: effective,
                previousEffectiveDuration: previousEffective,
                earnings: earnings,
                isExcludedFromStats: isExcluded
            )
        } catch {
            // 保存失败:回滚刚插入的记录,避免它被后续 autosave 意外落库;
            // 计时状态由 teardown 正常清理,提示用户「未保存」,整体与「未记录」保持一致。
            modelContext.delete(record)
            lastErrorNotice = "保存失败,本次记录未保存"
            print("保存记录失败: \(error)")
        }
    }

    /// 对比基线查找,必须在插入新记录之前调用:
    /// 1. 「今日首拉」按当天判定:开始日期当天此前没有任何记录 → 返回 nil(与昨天/历史无关);
    /// 2. 当天已有记录 → 返回最近一条有效(非超时)记录的带薪时长作为对比基线
    ///    (当天第二次拉时基线即当天第一条;当天记录全为超时时回退到更早的有效记录)。
    private func previousEffectiveDuration(before startDate: Date) -> TimeInterval? {
        let descriptor = FetchDescriptor<PoopRecord>(sortBy: [SortDescriptor(\.endDate, order: .reverse)])
        let records = (try? modelContext.fetch(descriptor)) ?? []
        let calendar = Calendar.current

        let hasRecordToday = records.contains { calendar.isDate($0.startDate, inSameDayAs: startDate) }
        guard hasRecordToday else { return nil }

        guard let last = records.first(where: { $0.endDate <= startDate && !$0.isOvertimeExcluded }) else { return nil }
        return last.effectiveDuration
    }
}
