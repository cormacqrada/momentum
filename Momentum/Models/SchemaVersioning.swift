import Foundation
import SwiftData

/// Versioned-schema scaffold for Momentum's SwiftData store.
///
/// The schema is pinned at the version that ships with 1.0 so that future
/// model changes migrate cleanly. Lightweight/automatic migrations (such as
/// adding an optional property) require no custom stage — SwiftData handles
/// them automatically. For structural changes that need transformation, add a
/// new version and an explicit `MigrationStage`.
///
/// To evolve the schema:
/// 1. Add an `enum SchemaV2: VersionedSchema` declaring the updated models
///    (typically with version-specific `@Model` classes when transforms are
///    needed).
/// 2. Add a `MigrationStage` to `MomentumMigrationPlan.stages` describing how
///    to move from `SchemaV1` to `SchemaV2` (`.lightweight`, `.custom`, or
///    `.migration`).
/// 3. Set `MomentumMigrationPlan.currentVersion` to `SchemaV2.self`.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            Habit.self,
            Completion.self,
            Protection.self,
            Program.self,
            Milestone.self
        ]
    }
}

/// The migration plan ties together all schema versions and the stages that
/// move data between them. There is currently a single version (V1), so there
/// are no stages — but wiring the plan now means the first post-launch change
/// only requires adding V2 + a stage rather than retrofitting the whole
/// versioning infrastructure.
enum MomentumMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }

    static var stages: [MigrationStage] { [] }

    static var currentVersion: (any VersionedSchema.Type)? { SchemaV1.self }
}
