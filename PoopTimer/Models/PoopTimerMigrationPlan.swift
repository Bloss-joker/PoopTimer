import SwiftData

/// 数据库迁移计划(文档 #9)。
/// 当前只有 v1、无迁移阶段:模型未改动,存量数据库(实体名与字段一致)直接被识别为 v1,数据无损。
/// 未来加字段:新增 PoopTimerSchemaV2,在 schemas 追加并在 stages 添加 lightweight 迁移阶段。
enum PoopTimerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [PoopTimerSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
