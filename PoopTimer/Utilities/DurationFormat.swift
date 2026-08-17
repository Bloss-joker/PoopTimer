import Foundation

/// 时长格式化:精确到秒,如「15 分 32 秒」「1 小时 5 分 3 秒」。
/// 所有时长展示统一走这里,避免各处格式不一致。
enum DurationFormat {
    static func string(from seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours) 小时 \(minutes) 分 \(secs) 秒"
        }
        if minutes > 0 {
            return "\(minutes) 分 \(secs) 秒"
        }
        return "\(secs) 秒"
    }
}
