import SwiftData
import SwiftUI

@main
struct PoopTimerApp: App {
    private let container: ModelContainer
    @State private var timerService: TimerService
    @State private var notificationService: NotificationService

    init() {
        do {
            container = try ModelContainer(for: PoopRecord.self, WorkSchedule.self)
        } catch {
            // 数据库初始化失败属于严重错误,直接暴露,便于早期发现。
            fatalError("无法初始化数据库: \(error)")
        }

        // 装配服务:TimerService 强引用 NotificationService,后者弱引用前者,无循环引用。
        let timer = TimerService(modelContext: container.mainContext)
        let notifier = NotificationService(modelContext: container.mainContext)
        timer.notificationService = notifier
        notifier.timerService = timer
        // 若启动时恢复流程已结算(无进行中计时),清掉可能残留的超时提醒。
        if !timer.isRunning {
            notifier.cancelTimeoutReminder()
        }
        _timerService = State(initialValue: timer)
        _notificationService = State(initialValue: notifier)

        // 首次启动请求通知权限(仅真实启动路径;预览不会走这里)。
        Task { await notifier.requestAuthorization() }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(timerService)
                .environment(notificationService)
        }
        .modelContainer(container)
    }
}
