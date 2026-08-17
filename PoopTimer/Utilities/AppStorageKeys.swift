import Foundation

/// 所有 UserDefaults 键名统一定义在这里,避免各处拼写不一致。
enum AppStorageKeys {
    /// 进行中计时的开始时间戳(秒),0 表示无进行中的计时。
    static let activeTimerStartTimestamp = "activeTimerStartTimestamp"
    /// 月薪,里程碑 4 使用。
    static let monthlySalary = "monthlySalary"
}
