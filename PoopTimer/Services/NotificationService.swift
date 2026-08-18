import Foundation
import Observation
import SwiftData
import UserNotifications

/// 通知服务(文档 7.1):整点提醒、超时提醒的调度与操作处理。
@MainActor
@Observable
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    // MARK: - 常量

    /// 超时提醒间隔:Debug 构建 3 分钟(便于测试),Release 构建 20 分钟(正式值)。
    /// 由编译 flag 自动区分,发布前无需手动修改。
    #if DEBUG
    static let timeoutInterval: TimeInterval = 3 * 60
    #else
    static let timeoutInterval: TimeInterval = 20 * 60
    #endif

    static let reminderCategoryID = "POOP_REMINDER"
    static let timeoutCategoryID = "POOP_TIMEOUT"
    static let reminderIdentifierPrefix = "poop_reminder_"
    static let timeoutIdentifier = "poop_timeout"

    static let startActionID = "START_ACTION"
    static let ignoreActionID = "IGNORE_ACTION"
    static let continueActionID = "CONTINUE_ACTION"
    static let stopActionID = "STOP_ACTION"

    // MARK: - 依赖

    private let center = UNUserNotificationCenter.current()
    private let modelContext: ModelContext
    /// 由 App 装配;weak 避免与 TimerService 互相强引用。
    weak var timerService: TimerService?
    /// 日期变化观察者 token。持有它使观察者保持注册;token 释放时系统自动注销该 block 观察者(iOS 9+),
    /// 且闭包捕获的是 weak self 无循环引用,因此不需要(也不能)写 deinit 手动注销——
    /// @MainActor 类的 deinit 是非隔离上下文,访问此属性会编译报错。
    private var dayChangeObserver: NSObjectProtocol?

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        super.init()
        center.delegate = self
        registerCategories()
        // App 启动时调度当天整点提醒(不在此请求权限,权限请求由 App 入口触发)
        Task {
            await scheduleTodayHourlyReminders()
        }
        // 日期变化(跨天、改时区)时重新调度
        dayChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.scheduleTodayHourlyReminders()
            }
        }
    }

    // MARK: - 权限与类别

    /// 请求通知权限(App 首次启动时由 App 入口调用;设置页也可重新请求)。
    /// 授权成功后立即补调度当天整点提醒:首次启动时请求与调度并发执行,
    /// 调度大概率在「未决定」状态被跳过,不补一次当天就收不到提醒
    /// (等下次回前台才生效)。重复调度是幂等的,同一整点会覆盖而非堆叠。
    func requestAuthorization() async {
        let granted = try? await center.requestAuthorization(options: [.alert, .sound])
        if granted == true {
            await scheduleTodayHourlyReminders()
        }
    }

    /// 注册两个通知类别(整点提醒、超时提醒)及其操作按钮。
    private func registerCategories() {
        let startAction = UNNotificationAction(identifier: Self.startActionID, title: "开拉", options: [.foreground])
        let ignoreAction = UNNotificationAction(identifier: Self.ignoreActionID, title: "忽略", options: [])
        let reminderCategory = UNNotificationCategory(
            identifier: Self.reminderCategoryID,
            actions: [startAction, ignoreAction],
            intentIdentifiers: [],
            options: []
        )

        let continueAction = UNNotificationAction(identifier: Self.continueActionID, title: "在拉", options: [.foreground])
        let stopAction = UNNotificationAction(identifier: Self.stopActionID, title: "不拉了", options: [.foreground])
        let timeoutCategory = UNNotificationCategory(
            identifier: Self.timeoutCategoryID,
            actions: [continueAction, stopAction],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([reminderCategory, timeoutCategory])
    }

    // MARK: - 整点提醒(文档 7.1.3)

    /// 取消今天剩余的整点提醒(开始计时后、当天已拉过后调用)。
    func cancelTodayReminders() {
        // 回调是 @Sendable 闭包,可能在任意线程执行:
        // 1) 静态属性受 @MainActor 隔离,先在主线程上下文取出(String 是 Sendable);
        // 2) 不捕获 center(非 Sendable),在回调内重新获取线程安全的单例。
        let prefix = Self.reminderIdentifierPrefix
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    /// 为当天调度工作时段内的整点提醒。
    /// 跳过:无通知权限、周六/周日、当天已有拉屎记录、已过去的整点。
    func scheduleTodayHourlyReminders() async {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let calendar = Calendar.current
        let now = Date()

        // 1. 周六(7)、周日(1)不调度
        let weekday = calendar.component(.weekday, from: now)
        guard weekday != 1, weekday != 7 else { return }

        // 2. 当天已拉过 → 不调度
        guard !hasRecordToday(calendar: calendar) else { return }

        // 3. 计时进行中 → 不调度
        // 点通知「开拉」会唤醒 App 并触发 scenePhase .active,若不加此守卫,
        // 刚被取消的整点提醒会被重新调度。
        guard timerService?.isRunning != true else { return }

        // 4. 收集各工作时段内的整点
        var fireDates: [Date] = []
        for schedule in fetchSchedules() {
            let firstHour = Int(ceil(Double(schedule.startMinutes) / 60.0))
            let lastHour = (schedule.endMinutes - 1) / 60
            guard firstHour <= lastHour else { continue }
            for hour in firstHour...lastHour {
                if let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) {
                    fireDates.append(fire)
                }
            }
        }

        // 5. 过滤已过去的时间点(留 60 秒余量,避免恰好卡在整点时立即触发)
        fireDates = fireDates.filter { $0.timeIntervalSince(now) > 60 }

        // 6. 落库前再校验一次:本方法是异步的,与「开始计时取消提醒」「当天首拉结束取消提醒」
        // 存在竞态——若此刻已进入计时或当天已有记录,放弃调度,防止已取消的提醒复活。
        guard timerService?.isRunning != true, !hasRecordToday(calendar: calendar) else { return }

        // 7. 逐个调度。identifier 按整点命名:同一整点重复调度会覆盖而不是堆叠。
        for fire in fireDates {
            let content = UNMutableNotificationContent()
            content.title = "是否开拉?"
            content.body = "点击「开拉」开始计时。"
            content.categoryIdentifier = Self.reminderCategoryID
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let hour = calendar.component(.hour, from: fire)
            let request = UNNotificationRequest(
                identifier: "\(Self.reminderIdentifierPrefix)\(hour)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    // MARK: - 超时提醒(文档 2.3.2 / 7.1.5)

    /// 安排一条超时提醒(计时开始后、点「在拉」后调用)。
    func scheduleTimeoutReminder() async {
        // 防止「开始后立刻停止」的竞态:取消先于本调度完成时,不再补发幽灵通知。
        guard timerService?.isRunning == true else { return }
        let minutes = Int(Self.timeoutInterval / 60)
        let content = UNMutableNotificationContent()
        content.title = "还在拉吗?"
        content.body = "已超过 \(minutes) 分钟,是否继续?"
        content.categoryIdentifier = Self.timeoutCategoryID
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Self.timeoutInterval, repeats: false)
        let request = UNNotificationRequest(identifier: Self.timeoutIdentifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    /// 取消未触发的超时提醒(停止计时时调用)。
    func cancelTimeoutReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.timeoutIdentifier])
    }

    // MARK: - 数据查询

    private func fetchSchedules() -> [WorkSchedule] {
        let descriptor = FetchDescriptor<WorkSchedule>(sortBy: [SortDescriptor(\.startMinutes)])
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    private func hasRecordToday(calendar: Calendar) -> Bool {
        let dayStart = calendar.startOfDay(for: Date())
        let descriptor = FetchDescriptor<PoopRecord>()
        let records = (try? modelContext.fetch(descriptor)) ?? []
        return records.contains { $0.startDate >= dayStart }
    }

    // MARK: - UNUserNotificationCenterDelegate(文档 7.1.4)

    /// 前台收到通知时也展示。
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// 处理通知按钮操作。TimerService 的 start/stop 自带状态守卫,已结束的计时不会被误操作。
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run {
            switch response.actionIdentifier {
            case Self.startActionID:
                // 开拉:开始计时(计时中则忽略)
                self.timerService?.start()
            case Self.ignoreActionID:
                // 忽略:什么都不做
                break
            case Self.continueActionID:
                // 在拉:计时仍在进行才重置超时提醒
                if self.timerService?.isRunning == true {
                    Task { await self.scheduleTimeoutReminder() }
                }
            case Self.stopActionID:
                // 不拉了:停止计时(未计时则忽略)
                self.timerService?.stop()
            default:
                break
            }
        }
    }
}
