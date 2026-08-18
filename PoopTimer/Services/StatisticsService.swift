import Foundation

/// 统计周期范围:[start, end),end 不含。
struct DateRange {
    let start: Date
    let end: Date
}

/// 周期聚合结果(文档 7.5)。
struct StatisticsSummary {
    let totalEffective: TimeInterval
    let count: Int
    let averageEffective: TimeInterval
    let maxEffective: TimeInterval
    /// 每日有效带薪时长,key = 当天 0 点。
    let dailyTotals: [Date: TimeInterval]
    let totalEarnings: Double
}

/// 统计计算(文档 7.5)。纯函数,便于单元测试。
/// 统计口径:基于有效带薪时长,而非实际时长。
enum StatisticsService {
    /// 自然周:周一到周日。
    static func weekRange(containing date: Date, calendar: Calendar = .current) -> DateRange {
        let startOfDay = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: startOfDay) // 1=周日 ... 7=周六
        let daysFromMonday = (weekday + 5) % 7 // 周一->0 ... 周日->6
        let monday = calendar.date(byAdding: .day, value: -daysFromMonday, to: startOfDay) ?? startOfDay
        let nextMonday = calendar.date(byAdding: .day, value: 7, to: monday) ?? monday
        return DateRange(start: monday, end: nextMonday)
    }

    /// 自然月:1 号到月末。
    static func monthRange(containing date: Date, calendar: Calendar = .current) -> DateRange {
        let startOfDay = calendar.startOfDay(for: date)
        let comps = calendar.dateComponents([.year, .month], from: startOfDay)
        let firstDay = calendar.date(from: comps) ?? startOfDay
        let nextMonthFirst = calendar.date(byAdding: .month, value: 1, to: firstDay) ?? firstDay
        return DateRange(start: firstDay, end: nextMonthFirst)
    }

    /// 聚合周期内的记录:总时长、次数、平均、最长、每日分布、总收益。
    static func summary(
        records: [PoopRecord],
        in range: DateRange,
        monthlySalary: Double,
        dailyWorkMinutes: Int,
        calendar: Calendar = .current
    ) -> StatisticsSummary {
        // 超时不计入的记录(超过 60 分钟)排除在统计之外
        let filtered = records.filter {
            $0.startDate >= range.start && $0.startDate < range.end && !$0.isOvertimeExcluded
        }
        let total = filtered.reduce(0) { $0 + $1.effectiveDuration }
        let count = filtered.count
        let average = count > 0 ? total / Double(count) : 0
        let maxEffective = filtered.map(\.effectiveDuration).max() ?? 0

        var daily: [Date: TimeInterval] = [:]
        for record in filtered {
            let day = calendar.startOfDay(for: record.startDate)
            daily[day, default: 0] += record.effectiveDuration
        }

        // 总收益:逐条记录按分钟取整后求和,与结果卡片的单次收益口径一致。
        // 若先聚合秒数再取整,两次 90 秒会得到 3 分钟的钱,与两张卡片(2+2=4 分钟)对不上。
        let earnings = filtered.reduce(0.0) { partial, record in
            partial + EarningsService.earnings(
                effectiveDuration: record.effectiveDuration,
                monthlySalary: monthlySalary,
                dailyWorkMinutes: dailyWorkMinutes
            )
        }
        return StatisticsSummary(
            totalEffective: total,
            count: count,
            averageEffective: average,
            maxEffective: maxEffective,
            dailyTotals: daily,
            totalEarnings: earnings
        )
    }
}
