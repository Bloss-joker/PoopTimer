import SwiftData
import SwiftUI

/// 设置页(里程碑 2):工作时段的添加/删除。里程碑 4 加入月薪设置。
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerService.self) private var timerService
    @Query(sort: \WorkSchedule.startMinutes) private var schedules: [WorkSchedule]
    @AppStorage(AppStorageKeys.monthlySalary) private var monthlySalary: Double = 0
    @State private var showingAddSheet = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(schedules) { schedule in
                        Text("\(WorkTimeCalculator.formatMinute(schedule.startMinutes)) - \(WorkTimeCalculator.formatMinute(schedule.endMinutes))")
                    }
                    .onDelete(perform: deleteSchedules)

                    Button {
                        showingAddSheet = true
                    } label: {
                        Label("添加时段", systemImage: "plus.circle")
                    }
                } header: {
                    Text("工作时段")
                } footer: {
                    Text("可添加多个时段,如 08:00-11:30、13:00-17:00。休息日(周六、周日)不计入。修改后立即生效。")
                }

                Section {
                    TextField("月薪(元)", value: $monthlySalary, format: .number)
                        .keyboardType(.decimalPad)
                } header: {
                    Text("月薪(可选)")
                } footer: {
                    Text("用于计算带薪收益:时薪 = 月薪 ÷ 21.75 ÷ 每日工作小时数。不填则收益显示为 0。")
                }
            }
            .overlay {
                if schedules.isEmpty {
                    ContentUnavailableView(
                        "还没有工作时段",
                        systemImage: "clock.badge.questionmark",
                        description: Text("点击「添加时段」设置上下班时间")
                    )
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                AddScheduleSheet()
            }
        }
    }

    private func deleteSchedules(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(schedules[index])
        }
        try? modelContext.save()
        timerService.refreshSchedules()
    }
}

/// 添加工作时段弹窗:两个时间选择器 + 保存。
private struct AddScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerService.self) private var timerService

    @State private var startTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? .now
    @State private var endTime = Calendar.current.date(from: DateComponents(hour: 18, minute: 0)) ?? .now

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("上班", selection: $startTime, displayedComponents: .hourAndMinute)
                DatePicker("下班", selection: $endTime, displayedComponents: .hourAndMinute)
            }
            .navigationTitle("添加时段")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(endMinute <= startMinute)
                }
            }
        }
    }

    private var startMinute: Int { WorkTimeCalculator.minuteOfDay(for: startTime) }
    private var endMinute: Int { WorkTimeCalculator.minuteOfDay(for: endTime) }

    private func save() {
        let schedule = WorkSchedule(startMinutes: startMinute, endMinutes: endMinute)
        modelContext.insert(schedule)
        try? modelContext.save()
        timerService.refreshSchedules()
        dismiss()
    }
}
