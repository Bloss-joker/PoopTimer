import Foundation
import SwiftUI

/// 停止计时后的结果卡片(文档 2.4):实际/带薪时长、本次收益、与上次对比。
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
                    resultRow("实际时长", "\(result.actualMinutes) 分钟")
                    resultRow("带薪时长", "\(result.effectiveMinutes) 分钟")
                    resultRow("本次收益", String(format: "%.2f 元", result.earnings))
                    resultRow("对比上次", comparisonText)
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

    private var comparisonText: String {
        guard let previous = result.previousEffectiveMinutes else { return "首拉" }
        let diff = result.effectiveMinutes - previous
        if diff > 0 { return "比上次多 \(diff) 分钟" }
        if diff < 0 { return "比上次少 \(-diff) 分钟" }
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
