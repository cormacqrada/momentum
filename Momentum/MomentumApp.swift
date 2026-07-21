import SwiftUI
import SwiftData

@main
struct MomentumApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
.modelContainer(for: [Habit.self, Completion.self, Protection.self, Program.self, Milestone.self])
    }
}
