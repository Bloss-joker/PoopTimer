import Foundation
import SwiftData
import SwiftUI

/// 记录修正弹窗(文档 2.5):仅可修改实际时长(分钟),
/// 结束时间 = 开始时间 + 新时长,有效带薪时长按工作时段重新截断;不支持删除记录。
struct RecordEditSheet: View {
    let record: PoopRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var minutes: Double

    init(record: PoopRecord) {
        self.record = record
        _minutes = State(initialValue: record.actualDuration / 60)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("日期", value: Self.dateFormatter.string(from: record.startDate))
                    LabeledContent("开始时间", value: Self.timeFormatter.string(from: record.startDate))
                    LabeledContent("原实际时长", value: DurationFormat.string(from: record.actualDuration))
                } header: {
                    Text("记录信息(不可修改)")
                } footer: {
                    Text("仅可修正实际时长;开始时间、日期不支持修改。")
                }

                Section {
                    TextField("实际时长(分钟)", value: $minutes, format: .number)
                        .keyboardType(.decimalPad)
                } header: {
                    Text("修正时长")
                }

                if minutes > 0 {
                    Section("修正后") {
                        LabeledContent("结束时间", value: Self.timeFormatter.string(from: newEndDate))
                        LabeledContent("实际时长", value: DurationFormat.string(from: clampedActualDuration))
                        LabeledContent("带薪时长", value: DurationFormat.string(from: newEffectiveDuration))
                        if isClamped {
                            LabeledContent("注意") {
                                Text("已按当天 23:59:59 截断")
                                    .foregroundStyle(.orange)
                            }
                        }
                        if willBeExcluded {
                            LabeledContent("注意") {
                                Text("超过 60 分钟,不计入统计")
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
            }
            .navigationTitle("修正时长")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(minutes <= 0 || clampedActualDuration < 1)
                }
            }
        }
    }

    // MARK: - 计算

    /// 新结束时间 = 开始时间 + 新时长;钳制到开始日当天 23:59:59,避免跨天
    /// (文档口径:不支持跨天,下班截断由工作时段重叠计算自然实现)。
    private var newEndDate: Date {
        let raw = record.startDate.addingTimeInterval(minutes * 60)
        let calendar = Calendar.current
        let dayEnd = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: record.startDate) ?? raw
        return min(raw, dayEnd)
    }

    /// 实际时长一律从钳制后的 endDate 反算,保证「实际时长 = 结束 - 开始」永成立,
    /// 输入再大也不会出现 25 小时的实际时长与几小时的结束时间互相矛盾。
    private var clampedActualDuration: TimeInterval {
        max(0, newEndDate.timeIntervalSince(record.startDate))
    }

    /// 输入是否被钳制(输入时长超过当天剩余时间),用于预览提示。
    private var isClamped: Bool {
        minutes * 60 > clampedActualDuration + 0.5
    }

    private var newEffectiveDuration: TimeInterval {
        let descriptor = FetchDescriptor<WorkSchedule>()
        let schedules = (try? modelContext.fetch(descriptor)) ?? []
        return WorkTimeCalculator.effectiveDuration(from: record.startDate, to: newEndDate, schedules: schedules)
    }

    /// 修正后是否超过 60 分钟上限(超时不计入),基于钳制后的实际时长判定。
    private var willBeExcluded: Bool {
        clampedActualDuration > TimerService.maximumRecordDuration
    }

    private func save() {
        record.actualDuration = clampedActualDuration
        record.endDate = newEndDate
        record.effectiveDuration = newEffectiveDuration
        // 修正后重新判定超时标记:改回 60 分钟内自动恢复计入统计
        record.isOvertimeExcluded = willBeExcluded
        try? modelContext.save()
        dismiss()
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEE"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}
