import SwiftUI

/// 设置页占位。里程碑 2 加入工作时段设置,里程碑 4 加入月薪设置。
struct SettingsView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "设置功能开发中",
                systemImage: "gearshape",
                description: Text("里程碑 2 加入工作时段设置\n里程碑 4 加入月薪设置")
            )
            .navigationTitle("设置")
        }
    }
}
