import Foundation
import SwiftData

/// 工作时段设置(文档 6.1)。时间以「当天第几分钟」存储(0-1439),便于截断计算。
@Model
final class WorkSchedule {
    var id: UUID
    /// 例如 480 表示 08:00
    var startMinutes: Int
    /// 例如 690 表示 11:30
    var endMinutes: Int

    init(id: UUID = UUID(), startMinutes: Int, endMinutes: Int) {
        self.id = id
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
    }
}
