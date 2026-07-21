import Foundation
import SwiftData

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
}

struct CadenceConfig: Codable {
    var frequency: Int?
    var days: [Int]?
    var dayOfMonth: Int?
    var intervalDays: Int?
    var intervalMonths: Int?
    
    init(frequency: Int? = nil, days: [Int]? = nil, dayOfMonth: Int? = nil, intervalDays: Int? = nil, intervalMonths: Int? = nil) {
        self.frequency = frequency
        self.days = days
        self.dayOfMonth = dayOfMonth
        self.intervalDays = intervalDays
        self.intervalMonths = intervalMonths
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
    
    // Computed accessor for convenience
    var cadenceConfig: CadenceConfig {
        get {
            CadenceConfig(
                frequency: cadenceFrequency,
                days: cadenceDays,
                dayOfMonth: cadenceDayOfMonth,
                intervalDays: cadenceIntervalDays,
                intervalMonths: cadenceIntervalMonths
            )
        }
        set {
            cadenceFrequency = newValue.frequency
            cadenceDays = newValue.days
            cadenceDayOfMonth = newValue.dayOfMonth
            cadenceIntervalDays = newValue.intervalDays
            cadenceIntervalMonths = newValue.intervalMonths
        }
    }
    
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
        self.sortOrder = sortOrder
        self.completions = []
        self.protections = []
    }
    
    var isArchived: Bool {
        archivedAt != nil
    }
}

// MARK: - Completion

@Model
final class Completion {
    var id: UUID
    var timestamp: Date
    var quantity: Int
    var source: String?
    
    var habit: Habit?
    
    init(habit: Habit, timestamp: Date = Date(), quantity: Int = 1, source: String? = nil) {
        self.id = UUID()
        self.timestamp = timestamp
        self.quantity = quantity
        self.source = source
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
    
    var habit: Habit?
    
    init(habit: Habit, type: ProtectionType, startDate: Date = Date(), endDate: Date? = nil) {
        self.id = UUID()
        self.type = type
        self.startDate = startDate
        self.endDate = endDate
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
    
    var linkedHabitIds: [UUID]
    
    @Relationship(deleteRule: .cascade)
    var milestones: [Milestone]?
    
    init(title: String, goal: String, markdown: String = "", linkedHabitIds: [UUID] = []) {
        self.id = UUID()
        self.title = title
        self.goal = goal
        self.markdown = markdown
        self.createdAt = Date()
        self.linkedHabitIds = linkedHabitIds
        self.milestones = []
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
