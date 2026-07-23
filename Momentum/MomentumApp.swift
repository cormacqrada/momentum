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
            // Build against the current (V2) versioned schema so the V1→V2
            // lightweight migration runs on first launch, adding sync metadata
            // + domain/detail fields to existing stores.
            let schema = Schema(versionedSchema: SchemaV2.self)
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
                    #if DEBUG
                    // Self-contained sync-layer validation against an in-process
                    // mock server. Runs only when explicitly requested via env
                    // var so it never affects normal launches; results print to
                    // the console (capturable via `simctl launch --console-pty`).
                    if ProcessInfo.processInfo.environment["MOMENTUM_RUN_SYNC_TEST"] == "1" {
                        await SyncTestHarness.run()
                    }
                    #endif
                    // Attach the offline-first sync layer. No-op (and fully
                    // offline) when no base URL/API key is configured, so the
                    // app stays usable without a backend. Sync is additive.
                    SyncService.shared.attach(container: container)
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
