import Foundation
import Observation
import SwiftData

/// 计时状态机(里程碑 1):手动开始/停止 + 状态持久化与恢复。
/// 后续里程碑将加入:工作时段截断(M2)、结果卡片与历史(M3)、通知(M5)、运动检测(M6)。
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

    /// 最近一次成功保存的记录时长(分钟),主页展示用。
    private(set) var lastSavedMinutes: Int?

    // MARK: - 私有

    private var ticker: Timer?
    private let modelContext: ModelContext
    private let defaults = UserDefaults.standard

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        recoverIfNeeded()
    }

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    // MARK: - 开始 / 停止

    func start() {
        guard !isRunning else { return }
        let startDate = Date()
        state = .running(startDate: startDate)
        // 持久化:App 被杀后靠这个字段恢复(见 recoverIfNeeded)。
        defaults.set(startDate.timeIntervalSince1970, forKey: AppStorageKeys.activeTimerStartTimestamp)
        startTicker()
    }

    func stop() {
        guard case .running(let startDate) = state else { return }
        let endDate = Date()
        let actual = endDate.timeIntervalSince(startDate)
        // 里程碑 1:有效时长 = 实际时长。里程碑 2 改为按工作时段截断。
        let effective = actual
        saveRecord(startDate: startDate, endDate: endDate, actual: actual, effective: effective)
        teardown()
    }

    // MARK: - 恢复

    private func recoverIfNeeded() {
        let timestamp = defaults.double(forKey: AppStorageKeys.activeTimerStartTimestamp)
        guard timestamp > 0 else { return }
        let startDate = Date(timeIntervalSince1970: timestamp)
        state = .running(startDate: startDate)
        startTicker()
        // 里程碑 2 将补充:若 startDate 已跨过当天最后下班时间,自动补算截断。
        // 里程碑 1 尚无工作时段概念,先原样恢复。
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
        elapsed = Date().timeIntervalSince(startDate)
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
            lastSavedMinutes = Int((actual / 60).rounded())
        } catch {
            // 保存失败不崩溃,打印日志便于排查;记录仍在上下文中,下次保存会重试。
            print("保存记录失败: \(error)")
        }
    }
}
