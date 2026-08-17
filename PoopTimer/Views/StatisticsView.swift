import Charts
import Foundation
import SwiftData
import SwiftUI

/// 统计页(里程碑 3-4):周/月统计 + 每日柱状图 + 收益 + 全部记录列表。
struct StatisticsView: View {
    private enum Period: String, CaseIterable, Identifiable {
        case week = "周"
        case month = "月"
        var id: String { rawValue }
    }

    @Environment(TimerService.self) private var timerService
    @Query(sort: \PoopRecord.startDate, order: .reverse) private var records: [PoopRecord]
    @AppStorage(AppStorageKeys.monthlySalary) private var monthlySalary: Double = 0
    @State private var period: Period = .week
    @State private var selectedDate: Date?
    @State private var editingRecord: PoopRecord?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("周期", selection: $period) {
                        ForEach(Period.allCases) { period in
                            Text(period.rawValue).tag(period)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("概览") {
                    LabeledContent("总带薪时长", value: DurationFormat.string(from: summary.totalEffective))
                    LabeledContent("总次数", value: "\(summary.count) 次")
                    LabeledContent("平均时长", value: DurationFormat.string(from: summary.averageEffective))
                    LabeledContent("最长一次", value: DurationFormat.string(from: summary.maxEffective))
                    LabeledContent("总收益", value: String(format: "%.2f 元", summary.totalEarnings))
                }

                Section("每日带薪时长(分钟)") {
                    chart
                        .frame(height: 200)
                    if let item = selectedBar {
                        Text("\(Self.dateFormatter.string(from: item.date)):\(item.minutes) 分钟")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("点击柱子查看当天时长")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }

                Section {
                    if records.isEmpty {
                        Text("暂无记录,快去拉一泡吧")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(records) { record in
                            Button {
                                editingRecord = record
                            } label: {
                                recordRow(record)
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                } header: {
                    Text("全部记录")
                } footer: {
                    Text("点击记录可修正实际时长(不支持删除)。")
                }
            }
            .navigationTitle("统计")
            .onChange(of: period) {
                selectedDate = nil // 切换周/月后清空选中,避免旧日期残留
            }
            .sheet(item: $editingRecord) { record in
                RecordEditSheet(record: record)
            }
        }
    }

    // MARK: - 周期与聚合

    private var range: DateRange {
        switch period {
        case .week: return StatisticsService.weekRange(containing: .now)
        case .month: return StatisticsService.monthRange(containing: .now)
        }
    }

    private var summary: StatisticsSummary {
        StatisticsService.summary(
            records: records,
            in: range,
            monthlySalary: monthlySalary,
            dailyWorkMinutes: timerService.dailyWorkMinutes
        )
    }

    // MARK: - 柱状图

    private var chart: some View {
        Chart {
            ForEach(chartData) { item in
                BarMark(
                    x: .value("日期", item.date, unit: .day),
                    y: .value("分钟", item.minutes)
                )
                .foregroundStyle(.brown.gradient)
            }

            // 选中柱子:辅助线 + 顶部气泡显示具体时长
            if let item = selectedBar {
                RuleMark(x: .value("选中", item.date, unit: .day))
                    .foregroundStyle(.gray.opacity(0.35))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text("\(item.minutes) 分钟")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                    }
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: period == .week ? 1 : 4)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.day(), centered: false)
            }
        }
    }

    /// 当前选中的柱子(把点击位置归一化到当天 0 点再匹配,因为 chartXSelection 返回的是当天的任意时刻)。
    private var selectedBar: DayBar? {
        guard let selectedDate else { return nil }
        let day = Calendar.current.startOfDay(for: selectedDate)
        return chartData.first { $0.date == day }
    }

    private var chartData: [DayBar] {
        let calendar = Calendar.current
        var days: [Date] = []
        var day = calendar.startOfDay(for: range.start)
        while day < range.end {
            days.append(day)
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return days.map { day in
            DayBar(date: day, minutes: Int(((summary.dailyTotals[day] ?? 0) / 60).rounded()))
        }
    }

    // MARK: - 记录行

    private func recordRow(_ record: PoopRecord) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.dateFormatter.string(from: record.startDate))
                    .font(.subheadline.weight(.medium))
                Text("\(Self.timeFormatter.string(from: record.startDate)) - \(Self.timeFormatter.string(from: record.endDate))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                if record.isOvertimeExcluded {
                    Text("超时不计入")
                        .font(.caption2.bold())
                        .foregroundStyle(.orange)
                }
                Text("带薪 \(DurationFormat.string(from: record.effectiveDuration))")
                    .font(.subheadline)
                Text("实际 \(DurationFormat.string(from: record.actualDuration))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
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
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}

/// 柱状图单条数据(Identifiable,供 Chart 使用)。
private struct DayBar: Identifiable {
    let date: Date
    let minutes: Int
    var id: Date { date }
}
