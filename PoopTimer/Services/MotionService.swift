import CoreMotion
import Foundation
import Observation

/// 运动检测服务(文档 7.2):计时中检测「起身行走」,持续达到固定阈值后自动停止计时。
@MainActor
@Observable
final class MotionService {
    /// 固定阈值:持续步行/跑步 3 秒自动停止(文档 v1.1,无灵敏度设置)。
    private let stopThreshold: TimeInterval = 3.0

    private let activityManager = CMMotionActivityManager()
    private var walkingStart: Date?
    private(set) var isMonitoring = false
    private(set) var isAuthorized = false

    /// 达到阈值时回调(由 TimerService 设置为停止计时)。
    var onWalkThresholdReached: (() -> Void)?

    var isAvailable: Bool { CMMotionActivityManager.isActivityAvailable() }

    func refreshAuthorization() {
        isAuthorized = CMMotionActivityManager.authorizationStatus() == .authorized
    }

    /// 开始实时监测。首次调用会触发系统「运动与健身」权限弹窗。
    func startMonitoring() {
        refreshAuthorization()
        guard isAvailable, !isMonitoring else { return }
        activityManager.startActivityUpdates(to: .main) { [weak self] activity in
            Task { @MainActor in
                self?.handle(activity)
            }
        }
        isMonitoring = true
    }

    func stopMonitoring() {
        activityManager.stopActivityUpdates()
        isMonitoring = false
        walkingStart = nil
    }

    /// 回前台时调用(文档 7.2.3):先查最近 30 秒活动状态。
    /// 若正处于步行/跑步,不立即停止(解锁瞬间的短暂走动可能误触发),
    /// 而是把步行视为已开始、继续实时监测,由 3 秒连续步行阈值判定;
    /// 若用户已经坐下,则无法补算,靠超时提醒/手动停止兜底。
    func checkOnForeground() {
        refreshAuthorization()
        guard isAvailable else { return }
        activityManager.queryActivityStarting(
            from: Date(timeIntervalSinceNow: -30),
            to: Date(),
            to: .main
        ) { [weak self] activities, error in
            if let error {
                // 查询失败(如权限被拒)时留日志便于排查;降级行为不变,仍尝试实时监测。
                print("查询最近活动状态失败: \(error)")
            }
            Task { @MainActor in
                guard let self else { return }
                if let latest = activities?.last, latest.walking || latest.running {
                    // 已知正在步行:预置起点,后续持续步行达到阈值即停止;
                    // 若坐下(静止更新)则起点被重置,不停止。
                    self.walkingStart = Date()
                }
                self.startMonitoring()
            }
        }
    }

    // MARK: - 内部

    /// 实时活动更新:连续步行/跑步达到阈值即触发停止,中断则重新计时。
    private func handle(_ activity: CMMotionActivity?) {
        // 能收到活动更新说明已授权,同步状态(权限弹窗授予后 UI 提示自愈)。
        if !isAuthorized { isAuthorized = true }
        guard let activity, activity.walking || activity.running else {
            walkingStart = nil
            return
        }
        if walkingStart == nil {
            walkingStart = Date()
        } else if let start = walkingStart, Date().timeIntervalSince(start) >= stopThreshold {
            stopMonitoring()
            onWalkThresholdReached?()
        }
    }
}
