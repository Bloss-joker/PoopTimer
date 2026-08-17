import SwiftData
import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            TimerView()
                .tabItem { Label("计时", systemImage: "timer") }
            StatisticsView()
                .tabItem { Label("统计", systemImage: "chart.bar") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
    }
}

#Preview {
    let container = try! ModelContainer(
        for: PoopRecord.self, WorkSchedule.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    return RootTabView()
        .environment(TimerService(modelContext: container.mainContext))
        .modelContainer(container)
}
