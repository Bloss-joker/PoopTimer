import SwiftData
import SwiftUI

struct RootTabView: View {
    /// 持久库初始化失败降级为内存库时为 true,顶部显示横幅提示(文档 #7)。
    var isUsingFallbackStore = false

    @Environment(\.scenePhase) private var scenePhase
    @Environment(TimerService.self) private var timerService
    @Environment(NotificationService.self) private var notificationService

    var body: some View {
        VStack(spacing: 0) {
            if isUsingFallbackStore {
                Label("数据存储异常,已进入临时模式:本次记录不会保存;如持续出现请卸载重装", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.vertical, 6)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity)
                    .background(.orange.opacity(0.1))
            }

            TabView {
                TimerView()
                    .tabItem { Label("计时", systemImage: "timer") }
                StatisticsView()
                    .tabItem { Label("统计", systemImage: "chart.bar") }
                SettingsView()
                    .tabItem { Label("设置", systemImage: "gearshape") }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // 回前台:重新调度整点提醒(权限/周末/当天已拉过均有守卫);
                // 计时中则先查最近运动状态,若在步行立即补算停止(文档 7.2.3)。
                Task { await notificationService.scheduleTodayHourlyReminders() }
                if timerService.isRunning {
                    timerService.motionService.checkOnForeground()
                }
            case .background:
                // 省电:后台停止运动监测(文档 7.2.3)。
                timerService.motionService.stopMonitoring()
            default:
                break
            }
        }
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Schema(versionedSchema: PoopTimerSchemaV1.self),
        migrationPlan: PoopTimerMigrationPlan.self,
        configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
    )
    return RootTabView()
        .environment(TimerService(modelContext: container.mainContext))
        .environment(NotificationService(modelContext: container.mainContext))
        .modelContainer(container)
}
