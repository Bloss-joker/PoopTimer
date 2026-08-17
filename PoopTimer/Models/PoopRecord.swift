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
    /// 记录创建时间
    var createdAt: Date

    init(
        id: UUID = UUID(),
        startDate: Date,
        endDate: Date,
        actualDuration: TimeInterval,
        effectiveDuration: TimeInterval,
        createdAt: Date = .now
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.actualDuration = actualDuration
        self.effectiveDuration = effectiveDuration
        self.createdAt = createdAt
    }
}
