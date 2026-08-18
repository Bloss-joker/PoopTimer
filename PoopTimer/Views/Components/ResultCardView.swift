import Foundation
import SwiftUI

/// 停止计时后的结果卡片(文档 2.4):实际/带薪时长(精确到秒)、本次收益(按分钟)、与上次对比(按秒)。
struct ResultCardView: View {
    let result: StopResult
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Text("本次战果")
                    .font(.title2.bold())
                    .padding(.top, 24)

                VStack(spacing: 14) {
                    resultRow("实际时长", DurationFormat.string(from: result.actualDuration))
                    resultRow("带薪时长", DurationFormat.string(from: result.effectiveDuration))
                    resultRow("本次收益", String(format: "%.2f 元", result.earnings))

                    Text(comparisonText)
                        .font(.headline)
                        .padding(.top, 4)

                    if result.isExcludedFromStats {
                        Label("本次超过 60 分钟,不计入统计与收益", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                .padding(.horizontal)

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("关闭")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .navigationTitle("结果")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }

    /// 对比上次的完整动态文案:首拉显示庆祝语,否则显示比上次长/短多少(按秒计算,差距不足 1 秒视为持平)。
    private var comparisonText: String {
        guard let previous = result.previousEffectiveDuration else { return "今日首拉!打开局面!" }
        let diff = result.effectiveDuration - previous
        if diff > 0.5 { return "比上次长 \(DurationFormat.string(from: diff))" }
        if diff < -0.5 { return "比上次短 \(DurationFormat.string(from: -diff))" }
        return "与上次持平"
    }

    private func resultRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
        }
    }
}
