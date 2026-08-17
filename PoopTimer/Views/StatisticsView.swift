import SwiftUI

/// 统计页占位。里程碑 3 加入记录列表,里程碑 4 加入周/月统计与柱状图。
struct StatisticsView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "统计功能开发中",
                systemImage: "chart.bar",
                description: Text("里程碑 3 加入记录列表\n里程碑 4 加入周/月统计与图表")
            )
            .navigationTitle("统计")
        }
    }
}
