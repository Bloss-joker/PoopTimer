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

        // 先合并重叠时段,再求重叠总和:兼容修复前产生的重叠数据,也自然实现「下班截断」
        // (超出最大下班时间的部分不会计入)。
        let overlapMinutes = mergeSlots(schedules).reduce(0) { partial, slot in
            partial + max(0, min(endMinute, slot.end) - max(startMinute, slot.start))
        }
        return TimeInterval(overlapMinutes * 60)
    }

    /// 两个时段是否重叠(端点相接不算重叠,如 08:00-12:00 与 12:00-13:00 合法)。
    static func rangesOverlap(_ s1: Int, _ e1: Int, _ s2: Int, _ e2: Int) -> Bool {
        s1 < e2 && s2 < e1
    }

    /// 按时段开始时间排序,合并重叠与相接的时段。
    /// 用于有效时长计算与每日工作分钟数(收益分母),保证重叠数据不会被重复计算。
    static func mergeSlots(_ schedules: [WorkSchedule]) -> [(start: Int, end: Int)] {
        let sorted = schedules.map { (start: $0.startMinutes, end: $0.endMinutes) }.sorted { $0.start < $1.start }
        var merged: [(start: Int, end: Int)] = []
        for slot in sorted {
            if let last = merged.last, slot.start <= last.end {
                merged[merged.count - 1] = (last.start, max(last.end, slot.end))
            } else {
                merged.append(slot)
            }
        }
        return merged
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
