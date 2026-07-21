import SwiftUI
import SwiftData

@main
struct MomentumApp: App {
    // Holds the most recent save failure so the root view can present it.
    @State private var saveError: SaveError?

    // SwiftData container built with the versioned schema + migration plan so
    // future model changes migrate cleanly. Constructed once at launch.
    private let container: ModelContainer

    init() {
        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            container = try ModelContainer(
                for: schema,
                migrationPlan: MomentumMigrationPlan.self
            )
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(container)
                .task {
                    // Reset any stale badge left by a delivered notification.
                    await NotificationService.shared.clearBadge()
                }
                .onReceive(NotificationCenter.default.publisher(for: .momentumSaveFailed)) { note in
                    let context = note.userInfo?["context"] as? String ?? "save changes"
                    let message = note.userInfo?["error"] as? String ?? "Please try again."
                    saveError = SaveError(context: context, message: message)
                }
                .alert(
                    saveError?.title ?? "",
                    isPresented: Binding(
                        get: { saveError != nil },
                        set: { if !$0 { saveError = nil } }
                    )
                ) {
                    Button("OK", role: .cancel) { saveError = nil }
                } message: {
                    if let saveError {
                        Text(saveError.message)
                    }
                }
        }
    }
}
