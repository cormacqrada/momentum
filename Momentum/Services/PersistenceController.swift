import Foundation
import SwiftData
import os

/// Broadcast when a SwiftData save fails so the UI can surface it to the user.
extension Notification.Name {
    static let momentumSaveFailed = Notification.Name("MomentumSaveFailed")
    /// Broadcast after a successful save so additive layers (e.g. SyncService)
    /// can push local changes without every call site having to opt in.
    static let momentumDataChanged = Notification.Name("MomentumDataChanged")
}

enum PersistenceLog {
    /// Central logger for persistence-layer errors (visible in Console.app).
    static let persistence = Logger(subsystem: "com.momentum-habit.app", category: "persistence")
}

/// Lightweight value type describing a save failure to display in an alert.
struct SaveError: Identifiable {
    let id = UUID()
    /// Human-readable description of what was being saved (e.g. "create habit").
    let context: String
    /// Localized error message from the underlying SwiftData/CoreData error.
    let message: String

    var title: String { "Couldn't \(context)" }
}

extension ModelContext {
    /// Persists pending changes, surfacing failures instead of swallowing them.
    ///
    /// On success this is equivalent to `try save()`. On failure the error is
    /// logged via `os.Logger` and a `.momentumSaveFailed` notification is posted
    /// so the app's root view can present an alert to the user. This replaces
    /// the silent `try? modelContext.save()` pattern that lost completions
    /// without any feedback.
    ///
    /// - Parameter contextDescription: A short, user-facing phrase describing
    ///   the operation, e.g. "create habit", "toggle completion".
    func saveSafely(contextDescription: String = "save changes") {
        guard hasChanges else { return }
        do {
            try save()
            // Notify additive layers (SyncService) that local data changed so
            // they can push. Sync is additive and optional; the app stays fully
            // functional offline regardless.
            NotificationCenter.default.post(name: .momentumDataChanged, object: nil)
        } catch {
            PersistenceLog.persistence.error(
                "\(contextDescription, privacy: .public) failed: \(String(describing: error), privacy: .public)"
            )
            NotificationCenter.default.post(
                name: .momentumSaveFailed,
                object: nil,
                userInfo: [
                    "context": contextDescription,
                    "error": error.localizedDescription
                ]
            )
        }
    }
}
