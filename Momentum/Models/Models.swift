import Foundation
import SwiftData

// MARK: - Domain

/// Plan domain. Drives the shape of the `detail` payload only. Mirrors the
/// shared OpenAPI `Domain` enum so chat-authored plans land with a domain the
/// app can render. `custom` covers anything outside the first-class domains.
enum Domain: String, Codable, CaseIterable {
    case workout
    case nutrition
    case learning
    case project
    case custom
}

// MARK: - Cadence Types

enum CadenceType: String, Codable, CaseIterable {
    case daily
    case multiplePerDay
    case specificDays
    case timesPerWeek
    case timesPerMonth
    case specificDate
    case everyNDays
    case everyNMonths
    case oneTime
}

struct CadenceConfig: Codable {
    var frequency: Int?
    var days: [Int]?
    var dayOfMonth: Int?
    var intervalDays: Int?
    var intervalMonths: Int?
    /// For `oneTime` only — the single due date (stored as a flattened
    /// `cadenceScheduledDate` on Habit, mirroring the other cadence fields).
    var scheduledFor: Date?
    
    init(frequency: Int? = nil, days: [Int]? = nil, dayOfMonth: Int? = nil, intervalDays: Int? = nil, intervalMonths: Int? = nil, scheduledFor: Date? = nil) {
        self.frequency = frequency
        self.days = days
        self.dayOfMonth = dayOfMonth
        self.intervalDays = intervalDays
        self.intervalMonths = intervalMonths
        self.scheduledFor = scheduledFor
    }
}

// MARK: - Habit

@Model
final class Habit {
    var id: UUID
    var name: String
    var emoji: String?
    var color: String  // Hex color for habit
    var quantityPerCompletion: Int  // Units logged per completion (e.g., 20 pages)
    var createdAt: Date
    var archivedAt: Date?
    var cadenceType: CadenceType
    var sortOrder: Int = 0  // For user-defined ordering within sections
    var reminderTime: Date?  // Optional daily reminder time; nil = no reminder
    
    // Flattened CadenceConfig properties
    var cadenceFrequency: Int?
    var cadenceDays: [Int]?
    var cadenceDayOfMonth: Int?
    var cadenceIntervalDays: Int?
    var cadenceIntervalMonths: Int?
    /// Flattened `CadenceConfig.scheduledFor` — the single due date for
    /// `.oneTime` habits. Mirrors how the other cadence fields are stored.
    var cadenceScheduledDate: Date?
    
    // Computed accessor for convenience
    var cadenceConfig: CadenceConfig {
        get {
            CadenceConfig(
                frequency: cadenceFrequency,
                days: cadenceDays,
                dayOfMonth: cadenceDayOfMonth,
                intervalDays: cadenceIntervalDays,
                intervalMonths: cadenceIntervalMonths,
                scheduledFor: cadenceScheduledDate
            )
        }
        set {
            cadenceFrequency = newValue.frequency
            cadenceDays = newValue.days
            cadenceDayOfMonth = newValue.dayOfMonth
            cadenceIntervalDays = newValue.intervalDays
            cadenceIntervalMonths = newValue.intervalMonths
            cadenceScheduledDate = newValue.scheduledFor
        }
    }
    
    // Sync metadata (SchemaV2). `remoteId` is the server-assigned id, set
    // after first push; `updatedAt` drives last-write-wins; `deletedAt` marks
    // tombstones. All optional so existing V1 rows migrate cleanly.
    var remoteId: UUID?
    var updatedAt: Date?
    var deletedAt: Date?
    
    /// Domain-specific detail payload (e.g. a workout day's exercises) stored
    /// as JSON. Shape varies by the owning Program's domain. See the shared
    /// OpenAPI contract's `Habit.detail`.
    var detail: Data?
    
    @Relationship(deleteRule: .cascade)
    var completions: [Completion]?
    
    @Relationship(deleteRule: .cascade)
    var protections: [Protection]?
    
    init(
        name: String,
        emoji: String? = nil,
        color: String = "#818cf8",
        quantityPerCompletion: Int = 1,
        cadenceType: CadenceType = .daily,
        cadenceConfig: CadenceConfig = CadenceConfig(),
        sortOrder: Int = 0,
        reminderTime: Date? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.emoji = emoji
        self.color = color
        self.quantityPerCompletion = quantityPerCompletion
        self.createdAt = Date()
        self.archivedAt = nil
        self.cadenceType = cadenceType
        self.reminderTime = reminderTime
        self.cadenceFrequency = cadenceConfig.frequency
        self.cadenceDays = cadenceConfig.days
        self.cadenceDayOfMonth = cadenceConfig.dayOfMonth
        self.cadenceIntervalDays = cadenceConfig.intervalDays
        self.cadenceIntervalMonths = cadenceConfig.intervalMonths
        self.cadenceScheduledDate = cadenceConfig.scheduledFor
        self.sortOrder = sortOrder
        self.completions = []
        self.protections = []
    }
    
    var isArchived: Bool {
        archivedAt != nil
    }
    
    /// Decode this habit's `detail` JSON as a `WorkoutDetail` (workout-domain
    /// habits). Returns nil if there is no detail or it isn't workout-shaped.
    var workoutDetail: WorkoutDetail? {
        guard let data = detail else { return nil }
        return try? JSONDecoder().decode(WorkoutDetail.self, from: data)
    }
}

// MARK: - Completion

@Model
final class Completion {
    var id: UUID
    var timestamp: Date
    var quantity: Int
    var source: String?
    /// Free-text note attached to a check-off (SchemaV2, per contract).
    var notes: String?
    
    // Sync metadata (SchemaV2).
    var remoteId: UUID?
    var updatedAt: Date?
    var deletedAt: Date?
    
    var habit: Habit?
    
    init(habit: Habit, timestamp: Date = Date(), quantity: Int = 1, source: String? = nil, notes: String? = nil) {
        self.id = UUID()
        self.timestamp = timestamp
        self.quantity = quantity
        self.source = source
        self.notes = notes
        self.habit = habit
    }
}

// MARK: - Protection

enum ProtectionType: String, Codable {
    case skip
    case pause
}

@Model
final class Protection {
    var id: UUID
    var type: ProtectionType
    var startDate: Date
    var endDate: Date?
    /// Reason for the skip/pause (SchemaV2, per contract).
    var reason: String?
    
    // Sync metadata (SchemaV2).
    var remoteId: UUID?
    var updatedAt: Date?
    var deletedAt: Date?
    
    var habit: Habit?
    
    init(habit: Habit, type: ProtectionType, startDate: Date = Date(), endDate: Date? = nil, reason: String? = nil) {
        self.id = UUID()
        self.type = type
        self.startDate = startDate
        self.endDate = endDate
        self.reason = reason
        self.habit = habit
    }
    
    var isActive: Bool {
        guard let endDate = endDate else {
            return Calendar.current.isDateInToday(startDate)
        }
        return Date() <= endDate
    }
}

// MARK: - Program

@Model
final class Program {
    var id: UUID
    var title: String
    var goal: String
    var markdown: String
    var createdAt: Date
    
    // SchemaV2: plan domain + provenance + domain detail.
    // Both are optional so the V1→V2 lightweight migration is trivially
    // additive (CoreData can't infer values for new non-optional attributes
    // on existing rows). The init always sets them for new programs; nil
    // (migrated V1 rows) is treated as `.custom` / `"app"` by the typed
    // accessors.
    var domain: String?
    var source: String?
    /// Plan-level domain detail payload stored as JSON (overview, split,
    /// duration, etc.). See the shared OpenAPI contract's `Program.detail`.
    var detail: Data?
    
    // Sync metadata (SchemaV2).
    var remoteId: UUID?
    var updatedAt: Date?
    var deletedAt: Date?
    
    var linkedHabitIds: [UUID]
    
    @Relationship(deleteRule: .cascade)
    var milestones: [Milestone]?
    
    init(title: String, goal: String, markdown: String = "", linkedHabitIds: [UUID] = [], domain: Domain = .custom, source: String = "app", detail: Data? = nil) {
        self.id = UUID()
        self.title = title
        self.goal = goal
        self.markdown = markdown
        self.createdAt = Date()
        self.domain = domain.rawValue
        self.source = source
        self.detail = detail
        self.linkedHabitIds = linkedHabitIds
        self.milestones = []
    }
    
    /// Typed accessor for `domain`; falls back to `.custom` for nil/unknown
    /// raw values (forward-compatible with future domains added to the
    /// contract, and for V1 rows that migrated without a domain).
    var domainEnum: Domain {
        Domain(rawValue: domain ?? "") ?? .custom
    }
    
    /// Typed accessor for `source`; falls back to `"app"` for nil.
    var sourceValue: String { source ?? "app" }
    
    /// Decode the plan-level `detail` JSON as a `WorkoutDetail` for
    /// workout-domain programs. Returns nil if absent or non-workout.
    var workoutDetail: WorkoutDetail? {
        guard let data = detail else { return nil }
        return try? JSONDecoder().decode(WorkoutDetail.self, from: data)
    }
}

// MARK: - Milestone

enum MilestoneTriggerType: String, Codable {
    case threshold
    case manual
}

enum MilestoneNodeType: String, Codable {
    case auto       // Purple - automatic unlock at threshold
    case checkpoint // Green - user-confirmed milestone
    case capstone   // Pink - final milestone
}

@Model
final class Milestone {
    var id: UUID
    var title: String
    var details: String?
    var triggerType: MilestoneTriggerType
    var triggerValue: Int
    var isCompleted: Bool
    var completedAt: Date?
    var order: Int
    
    // New properties for Duolingo-style program details
    var nodeType: MilestoneNodeType = MilestoneNodeType.auto
    var signal: Int = 0          // Quantity signal for checkpoint prompts
    var promptText: String? = nil  // Prompt text for checkpoints
    var color: String? = nil      // Hex color for custom styling
    
    // Sync metadata (SchemaV2).
    var remoteId: UUID?
    var updatedAt: Date?
    var deletedAt: Date?
    
    var program: Program?
    
    init(
        program: Program,
        title: String,
        triggerType: MilestoneTriggerType,
        triggerValue: Int,
        order: Int,
        details: String? = nil,
        nodeType: MilestoneNodeType = .auto,
        signal: Int = 0,
        promptText: String? = nil,
        color: String? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.details = details
        self.triggerType = triggerType
        self.triggerValue = triggerValue
        self.isCompleted = false
        self.completedAt = nil
        self.order = order
        self.nodeType = nodeType
        self.signal = signal
        self.promptText = promptText
        self.color = color
        self.program = program
    }
}
