import SwiftData
import SwiftUI
import UIKit
import UserNotifications

/// 设置页:工作时段(支持添加/编辑/删除)、通知权限、月薪设置。
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerService.self) private var timerService
    @Environment(NotificationService.self) private var notificationService
    @Query(sort: \WorkSchedule.startMinutes) private var schedules: [WorkSchedule]
    @AppStorage(AppStorageKeys.monthlySalary) private var monthlySalary: Double = 0
    @State private var showingAddSheet = false
    @State private var editingSchedule: WorkSchedule?
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(schedules) { schedule in
                        Button {
                            editingSchedule = schedule
                        } label: {
                            HStack {
                                Text("\(WorkTimeCalculator.formatMinute(schedule.startMinutes)) - \(WorkTimeCalculator.formatMinute(schedule.endMinutes))")
                                Spacer()
                                Image(systemName: "pencil")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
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
                    Text("点击时段可编辑,左滑可删除。时段之间不允许重叠。休息日(周六、周日)不计入。修改后立即生效。")
                }

                Section {
                    TextField("月薪(元)", value: $monthlySalary, format: .number)
                        .keyboardType(.decimalPad)
                } header: {
                    Text("月薪(可选)")
                } footer: {
                    Text("用于计算带薪收益:时薪 = 月薪 ÷ 21.75 ÷ 每日工作小时数。不填则收益显示为 0。")
                }

                Section {
                    LabeledContent("通知权限", value: notificationStatusText)
                    if notificationStatus == .denied {
                        Button("去系统设置开启") {
                            openSystemSettings()
                        }
                    } else if notificationStatus == .notDetermined {
                        Button("请求通知权限") {
                            Task { await requestNotificationPermission() }
                        }
                    }
                } header: {
                    Text("通知")
                } footer: {
                    Text("整点提醒与超时提醒需要通知权限。超时提醒当前为测试值 3 分钟,正式上线改为 20 分钟。")
                }
            }
            .task {
                await refreshNotificationStatus()
            }
            .sheet(item: $editingSchedule) { schedule in
                ScheduleSheet(schedule: schedule)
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
        }
        .sheet(isPresented: $showingAddSheet) {
            ScheduleSheet(schedule: nil)
        }
    }

    private func deleteSchedules(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(schedules[index])
        }
        try? modelContext.save()
        timerService.refreshSchedules()
    }

    // MARK: - 通知权限

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return "已开启"
        case .denied: return "已关闭"
        case .notDetermined: return "未请求"
        @unknown default: return "未知"
        }
    }

    private func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
    }

    private func requestNotificationPermission() async {
        await notificationService.requestAuthorization()
        await refreshNotificationStatus()
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

/// 工作时段弹窗:schedule 为 nil 时是新增,否则是编辑(预填原值,支持删除)。
private struct ScheduleSheet: View {
    let schedule: WorkSchedule?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerService.self) private var timerService

    @State private var startTime: Date
    @State private var endTime: Date
    @State private var showingDeleteConfirm = false
    @State private var showingOverlapAlert = false

    init(schedule: WorkSchedule?) {
        self.schedule = schedule
        let startMinute = schedule?.startMinutes ?? 9 * 60   // 新增默认 09:00
        let endMinute = schedule?.endMinutes ?? 18 * 60      // 新增默认 18:00
        _startTime = State(initialValue: Self.timeDate(minute: startMinute))
        _endTime = State(initialValue: Self.timeDate(minute: endMinute))
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("上班", selection: $startTime, displayedComponents: .hourAndMinute)
                DatePicker("下班", selection: $endTime, displayedComponents: .hourAndMinute)

                if schedule != nil {
                    Section {
                        Button(role: .destructive) {
                            showingDeleteConfirm = true
                        } label: {
                            Text("删除该时段")
                        }
                    }
                }
            }
            .navigationTitle(schedule == nil ? "添加时段" : "编辑时段")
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
            .confirmationDialog("确定删除该时段?", isPresented: $showingDeleteConfirm, titleVisibility: .visible) {
                Button("删除", role: .destructive) { delete() }
                Button("取消", role: .cancel) {}
            }
            .alert("时段与已有时段重叠", isPresented: $showingOverlapAlert) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("请调整时间,或先删除重叠的时段。相邻时段(如 08:00-12:00 与 12:00-13:00)可以保存。")
            }
        }
    }

    private var startMinute: Int { WorkTimeCalculator.minuteOfDay(for: startTime) }
    private var endMinute: Int { WorkTimeCalculator.minuteOfDay(for: endTime) }

    private func save() {
        // 不允许与已有时段重叠(编辑时排除自身)
        let existing = (try? modelContext.fetch(FetchDescriptor<WorkSchedule>())) ?? []
        let hasOverlap = existing.contains { slot in
            slot.id != schedule?.id
                && WorkTimeCalculator.rangesOverlap(startMinute, endMinute, slot.startMinutes, slot.endMinutes)
        }
        if hasOverlap {
            showingOverlapAlert = true
            return
        }

        if let schedule {
            schedule.startMinutes = startMinute
            schedule.endMinutes = endMinute
        } else {
            let newSchedule = WorkSchedule(startMinutes: startMinute, endMinutes: endMinute)
            modelContext.insert(newSchedule)
        }
        try? modelContext.save()
        timerService.refreshSchedules()
        dismiss()
    }

    private func delete() {
        // 先收起弹窗再删除,避免弹窗收起动画期间访问已删除的对象。
        dismiss()
        if let schedule {
            modelContext.delete(schedule)
            try? modelContext.save()
            timerService.refreshSchedules()
        }
    }

    /// 把「当天第几分钟」转成今天的 Date,供 DatePicker 显示。
    private static func timeDate(minute: Int) -> Date {
        Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now) ?? .now
    }
}
