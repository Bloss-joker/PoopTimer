import Foundation

/// 有效带薪时长计算(文档 7.4)。
/// 纯静态工具,不依赖 UI,便于以后写单元测试。
enum WorkTimeCalculator {
    /// 计算 [startDate, endDate] 与所有工作时段的重叠时长(秒)。
    /// 前提:起止在同一天内;跨天场景由 TimerService 恢复流程预先处理
    /// (把 endDate 钳制到开始日的最后下班时间)。
    static func effectiveDuration(from startDate: Date, to endDate: Date, schedules: [WorkSchedule]) -> TimeInterval {
        let calendar = Calendar.current
        guard calendar.isDate(startDate, inSameDayAs: endDate) else { return 0 }

        let startMinute = minuteOfDay(for: startDate)
        let endMinute = minuteOfDay(for: endDate)
        guard endMinute > startMinute else { return 0 }

        // 与每个时段求重叠,自然实现「下班截断」:超出最大下班时间的部分不会计入。
        let overlapMinutes = schedules.reduce(0) { partial, slot in
            partial + max(0, min(endMinute, slot.endMinutes) - max(startMinute, slot.startMinutes))
        }
        return TimeInterval(overlapMinutes * 60)
    }

    /// 某时刻是否落在任一工作时段内(用于主页提示)。
    static func isInWorkHours(_ date: Date, schedules: [WorkSchedule]) -> Bool {
        let minute = minuteOfDay(for: date)
        return schedules.contains { minute >= $0.startMinutes && minute < $0.endMinutes }
    }

    /// 当天最后下班时刻(所有时段的最大 endMinutes 对应的 Date)。当天无时段返回 nil。
    static func maxEndDate(onDay day: Date, schedules: [WorkSchedule]) -> Date? {
        guard let maxEnd = schedules.map(\.endMinutes).max() else { return nil }
        let calendar = Calendar.current
        return calendar.date(byAdding: .minute, value: maxEnd, to: calendar.startOfDay(for: day))
    }

    /// 当天第几分钟(0-1439)。
    static func minuteOfDay(for date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    /// 分钟数格式化展示,如 480 → "08:00"。
    static func formatMinute(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }
}
