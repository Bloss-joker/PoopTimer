import SwiftData
import SwiftUI

@main
struct PoopTimerApp: App {
    private let container: ModelContainer
    @State private var timerService: TimerService

    init() {
        do {
            container = try ModelContainer(for: PoopRecord.self, WorkSchedule.self)
        } catch {
            // 数据库初始化失败属于严重错误,直接暴露,便于早期发现。
            fatalError("无法初始化数据库: \(error)")
        }
        _timerService = State(initialValue: TimerService(modelContext: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(timerService)
        }
        .modelContainer(container)
    }
}
