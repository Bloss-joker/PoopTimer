import Foundation
import Observation
import SwiftData

/// 计时状态机。里程碑 2:工作时段截断 + 下班自动停止 + 恢复流程补算。
/// 后续里程碑将加入:结果卡片与历史(M3)、通知(M5)、运动检测(M6)。
enum PoopTimerState: Equatable {
    case idle
    case running(startDate: Date)
}

@MainActor
@Observable
final class TimerService {
    // MARK: - 对外状态(供视图观察)

    private(set) var state: PoopTimerState = .idle

    /// 已用时间(秒)。
    /// 注意:始终用「当前时间 - 开始时间」计算,而不是累加定时器次数,
    /// 这样 App 被挂起、定时器漏跳后,恢复前台时显示依然准确。
    private(set) var elapsed: TimeInterval = 0

    /// 最近一次成功保存的记录(分钟),主页展示用。
    private(set) var lastSavedActualMinutes: Int?
    private(set) var lastSavedEffectiveMinutes: Int?

    // MARK: - 私有

    private var ticker: Timer?
    private let modelContext: ModelContext
    private let defaults = UserDefaults.standard
    /// 工作时段缓存。设置页增删时段后调用 refreshSchedules() 刷新。
    private var workSchedules: [WorkSchedule] = []

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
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
        let startDate = Date()
        state = .running(startDate: startDate)
        // 持久化:App 被杀后靠这个字段恢复(见 recoverIfNeeded)。
        defaults.set(startDate.timeIntervalSince1970, forKey: AppStorageKeys.activeTimerStartTimestamp)
        startTicker()
    }

    func stop() {
        guard case .running(let startDate) = state else { return }
        refreshSchedules() // 停止时重新读取,防止设置被改后算旧账
        let endDate = Date()
        let actual = endDate.timeIntervalSince(startDate)
        let effective = WorkTimeCalculator.effectiveDuration(from: startDate, to: endDate, schedules: workSchedules)
        saveRecord(startDate: startDate, endDate: endDate, actual: actual, effective: effective)
        teardown()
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
            if let maxEnd = WorkTimeCalculator.maxEndDate(onDay: now, schedules: workSchedules),
               startDate < maxEnd, now > maxEnd {
                finalizeRecovered(startDate: startDate, endDate: now)
            } else {
                state = .running(startDate: startDate)
                startTicker()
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
        let effective = WorkTimeCalculator.effectiveDuration(from: startDate, to: endDate, schedules: workSchedules)
        saveRecord(startDate: startDate, endDate: endDate, actual: actual, effective: effective)
        teardown()
    }

    // MARK: - 内部

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        tick() // 立即刷新一次,避免等 1 秒才显示
    }

    private func tick() {
        guard case .running(let startDate) = state else { return }
        let now = Date()
        elapsed = now.timeIntervalSince(startDate)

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
    }

    private func saveRecord(startDate: Date, endDate: Date, actual: TimeInterval, effective: TimeInterval) {
        let record = PoopRecord(
            startDate: startDate,
            endDate: endDate,
            actualDuration: actual,
            effectiveDuration: effective
        )
        modelContext.insert(record)
        do {
            try modelContext.save()
            lastSavedActualMinutes = Int((actual / 60).rounded())
            lastSavedEffectiveMinutes = Int((effective / 60).rounded())
        } catch {
            // 保存失败不崩溃,打印日志便于排查;记录仍在上下文中,下次保存会重试。
            print("保存记录失败: \(error)")
        }
    }
}
