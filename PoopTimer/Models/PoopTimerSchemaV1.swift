import Foundation
import SwiftData

/// 数据模型 v1 的版本化 Schema(文档 #9)。
/// 模型类保持定义在 PoopRecord.swift / WorkSchedule.swift,此处仅引用——
/// 实体名与引入版本化迁移前的存量数据库完全一致,老数据被直接识别为 v1,无需迁移阶段、数据无损。
///
/// 未来修改模型时的标准流程:
/// 1. 新建 PoopTimerSchemaV2:把模型类复制进该 enum 内(嵌套),加字段,versionIdentifier 升为 (2,0,0);
/// 2. PoopTimerMigrationPlan.schemas 追加 v2,stages 添加 lightweight 迁移阶段(加字段用默认值即可);
/// 3. 业务代码改引 v2 的模型(或加 typealias 指向 v2)。
/// 存量用户数据库会按迁移计划平滑升级。
enum PoopTimerSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [PoopRecord.self, WorkSchedule.self]
    }
}
