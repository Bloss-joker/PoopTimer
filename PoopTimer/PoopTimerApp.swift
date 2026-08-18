import SwiftData
import SwiftUI

@main
struct PoopTimerApp: App {
    private let container: ModelContainer
    /// 持久库初始化失败时降级为内存库,顶部横幅提示用户(文档 #7)。
    private let isUsingFallbackStore: Bool
    @State private var timerService: TimerService
    @State private var notificationService: NotificationService

    init() {
        var fallback = false
        let resolved: ModelContainer
        do {
            resolved = try ModelContainer(for: PoopRecord.self, WorkSchedule.self)
        } catch {
            // 持久化库初始化失败(文件损坏/磁盘满等):降级到内存库,App 可用但不持久,
            // 界面横幅提示,而非直接崩溃。
            print("数据库初始化失败,降级到内存库: \(error)")
            fallback = true
            do {
                resolved = try ModelContainer(
                    for: PoopRecord.self, WorkSchedule.self,
                    configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                )
            } catch {
                // 内存库也失败属不可能场景,保留崩溃以便早期暴露。
                fatalError("内存库也初始化失败: \(error)")
            }
        }
        container = resolved
        isUsingFallbackStore = fallback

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
            RootTabView(isUsingFallbackStore: isUsingFallbackStore)
                .environment(timerService)
                .environment(notificationService)
        }
        .modelContainer(container)
    }
}
