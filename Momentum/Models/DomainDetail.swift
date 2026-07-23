import Foundation

// MARK: - Domain detail payloads
//
// Codable mirrors of the domain-specific `detail` payloads defined in the
// shared OpenAPI contract. Both Program and Habit carry a `detail: Data?`
// (JSON); these types decode/encode that JSON so views and the SyncService
// can work with typed values instead of raw dictionaries.
//
// Only the workout domain is implemented for the vertical slice. Nutrition,
// learning, and project are additive: add a new struct here and a typed
// accessor on Program/Habit when those domains ship.

/// Workout-domain detail. Stored on a Program (plan overview: weeks, split)
/// and on each linked Habit (a day's exercises).
///
/// Contract shape:
///   workout: { exercises: [{ name, sets, reps, weight, restSeconds }] }
/// `reps` and `weight` are strings in the contract (e.g. "5", "60kg",
/// "bodyweight") to allow free-form notation, so they stay strings here.
struct WorkoutDetail: Codable, Equatable {
    var exercises: [Exercise]
    /// Optional plan-level overview fields (weeks, split). Present on
    /// Program-level detail; omitted on per-Habit day detail. Kept optional
    /// so the same type decodes both shapes.
    var weeks: Int?
    var split: String?

    struct Exercise: Codable, Equatable, Identifiable {
        // Identifiable for SwiftUI ForEach; derived from name so list rows
        // are stable without requiring a server-assigned id.
        var id: String { name }
        var name: String
        var sets: Int?
        var reps: String?
        var weight: String?
        var restSeconds: Int?
    }
}

// MARK: - Domain detail encoding helpers

enum DomainDetail {
    /// Encode a workout detail payload to JSON `Data` for storage on a
    /// Program/Habit `detail` property. Returns nil on encode failure.
    static func encode(_ detail: WorkoutDetail) -> Data? {
        try? JSONEncoder().encode(detail)
    }

    /// Decode workout detail from stored JSON `Data`. Returns nil if absent
    /// or not workout-shaped.
    static func decodeWorkout(from data: Data?) -> WorkoutDetail? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(WorkoutDetail.self, from: data)
    }
}
