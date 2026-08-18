import Foundation
import SwiftUI

struct TimerView: View {
    @Environment(TimerService.self) private var timer

    var body: some View {
        @Bindable var timer = timer
        NavigationStack {
            VStack(spacing: 40) {
                Spacer()

                if timer.isRunning {
                    runningView
                } else {
                    idleView
                }

                Spacer()
            }
            .padding()
            .navigationTitle("带薪拉屎")
        }
        .sheet(item: $timer.lastResult) { result in
            ResultCardView(result: result)
        }
    }

    // MARK: - 计时中

    private var runningView: some View {
        VStack(spacing: 16) {
            Text("带薪拉屎中")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(formatElapsed(timer.elapsed))
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text("起身行走约 3 秒自动停止;跨越下班时间也会自动停止")
                .font(.caption)
                .foregroundStyle(.tertiary)
            if !timer.isInWorkHours {
                Label("当前不在工作时段,本次不计入带薪时长", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if !timer.motionService.isAvailable {
                Label("此设备不支持运动检测,请手动点击「结束」", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if !timer.motionService.isAuthorized {
                Label("运动检测未授权,自动停止不可用,请手动点击「结束」", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Button(role: .destructive) {
                timer.stop()
            } label: {
                Text("结束")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - 未计时

    private var idleView: some View {
        VStack(spacing: 16) {
            Button {
                timer.start()
            } label: {
                Text("开拉")
                    .font(.system(size: 34, weight: .bold))
                    .frame(width: 180, height: 180)
                    .background(Circle().fill(.brown.gradient))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            if let actual = timer.lastSavedActualDuration,
               let effective = timer.lastSavedEffectiveDuration {
                Text("上次:实际 \(DurationFormat.string(from: actual)) · 带薪 \(DurationFormat.string(from: effective))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let notice = timer.lastDiscardNotice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let notice = timer.lastErrorNotice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private func formatElapsed(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval)) // 防御性钳制,正常路径 tick 已保证非负
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
