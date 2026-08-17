import Foundation
import SwiftData

/// 拉屎记录。里程碑 1 只写入和保存;里程碑 3 展示历史,里程碑 4 统计。
@Model
final class PoopRecord {
    var id: UUID
    var startDate: Date
    var endDate: Date
    /// 实际时长(秒)
    var actualDuration: TimeInterval
    /// 有效带薪时长(秒)。里程碑 1 暂等于实际时长,里程碑 2 按工作时段截断。
    var effectiveDuration: TimeInterval
    /// 超过 60 分钟上限:记录保留但标记「超时不计入」,统计/收益/上次对比均排除。
    var isOvertimeExcluded: Bool
    /// 记录创建时间
    var createdAt: Date

    init(
        id: UUID = UUID(),
        startDate: Date,
        endDate: Date,
        actualDuration: TimeInterval,
        effectiveDuration: TimeInterval,
        isOvertimeExcluded: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.actualDuration = actualDuration
        self.effectiveDuration = effectiveDuration
        self.isOvertimeExcluded = isOvertimeExcluded
        self.createdAt = createdAt
    }
}
