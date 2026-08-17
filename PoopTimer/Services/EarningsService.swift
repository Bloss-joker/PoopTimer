import Foundation

/// 收益计算(文档 7.6)。纯函数,便于单元测试。
enum EarningsService {
    /// 时薪 = 月薪 / 21.75 / 每日工作小时数。
    /// 每日工作小时数 = 所有工作时段时长之和(如 08:00-11:30 + 13:00-17:00 = 7.5 小时)。
    static func hourlyRate(monthlySalary: Double, dailyWorkMinutes: Int) -> Double {
        guard monthlySalary > 0, dailyWorkMinutes > 0 else { return 0 }
        return monthlySalary / 21.75 / (Double(dailyWorkMinutes) / 60.0)
    }

    /// 收益 = 有效分钟数 ÷ 60 × 时薪。**按分钟计算,秒数不计入收益**(与时长显示口径区分)。
    static func earnings(effectiveDuration: TimeInterval, monthlySalary: Double, dailyWorkMinutes: Int) -> Double {
        let minutes = (effectiveDuration / 60).rounded()
        return minutes / 60.0 * hourlyRate(monthlySalary: monthlySalary, dailyWorkMinutes: dailyWorkMinutes)
    }
}
