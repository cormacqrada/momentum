import Foundation
import SwiftData

/// Versioned-schema scaffold for Momentum's SwiftData store.
///
/// The schema is pinned at the version that ships with 1.0 so that future
/// model changes migrate cleanly. Lightweight/automatic migrations (such as
/// adding an optional property, or a non-optional property with an inline
/// default) require no custom stage — SwiftData handles them via a
/// `.lightweight` migration stage. For structural changes that need
/// transformation, replace the stage with `.custom` or `.migration`.
///
/// To evolve the schema:
/// 1. Add an `enum SchemaVN: VersionedSchema` declaring the updated models
///    (the same `@Model` classes, evolved in place, plus a new version id).
/// 2. Add a `MigrationStage` to `MomentumMigrationPlan.stages` describing how
///    to move from the previous version to the new one (`.lightweight`,
///    `.custom`, or `.migration`).
/// 3. Set `MomentumMigrationPlan.currentVersion` to the new schema.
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

/// Schema V2 — Plans MCP sync layer + workout vertical slice.
///
/// Changes from V1 (all additive, so a lightweight migration is sufficient):
/// - Sync metadata added to every entity: `remoteId: UUID?`, `updatedAt: Date?`,
///   `deletedAt: Date?` (Habit, Program, Milestone, Completion, Protection).
/// - `Habit`: `detail: Data?` (domain detail JSON, e.g. a workout day's
///   exercises) and `cadenceScheduledDate: Date?` (flattened
///   `CadenceConfig.scheduledFor` for `.oneTime` habits).
/// - `CadenceType`: new `.oneTime` case (single dated checkable item).
/// - `CadenceConfig`: new `scheduledFor: Date?`.
/// - `Program`: `domain: String` (Domain enum raw value, defaults to `custom`),
///   `source: String` (defaults to `app`), `detail: Data?` (plan-level domain
///   detail JSON).
/// - `Completion`: `notes: String?`.
/// - `Protection`: `reason: String?`.
///
/// Because every new property is either optional or carries an inline default,
/// SwiftData populates existing V1 rows automatically — no custom transform is
/// needed.
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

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
/// move data between them. V1 → V2 is a lightweight migration (additive
/// optional/defaulted properties only), so no custom mapping stage is needed.
enum MomentumMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self]
    }

    static var stages: [MigrationStage] {
        // All V2 additions are optional or carry inline defaults, so SwiftData
        // can migrate V1 stores automatically. `.lightweight` lets SwiftData
        // infer the mapping; if a future change needs a transform, swap this
        // for `.custom` or `.migration`.
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)]
    }

    static var currentVersion: (any VersionedSchema.Type)? { SchemaV2.self }
}
