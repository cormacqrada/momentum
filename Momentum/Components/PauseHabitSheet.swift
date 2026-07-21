import SwiftUI
import SwiftData

struct PauseHabitSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let habit: Habit
    
    @State private var selectedDays: Int = 7
    @State private var customEndDate: Date = Date().addingTimeInterval(7 * 24 * 60 * 60)
    @State private var useCustomDate: Bool = false
    
    private let presetOptions: [(Int, String)] = [
        (3, "3 days"),
        (7, "1 week"),
        (14, "2 weeks"),
        (30, "1 month")
    ]
    
    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.xl) {
                // Habit info
                HStack(spacing: Theme.Spacing.md) {
                    Text(habit.emoji ?? "🎯")
                        .font(.system(size: 40))
                    
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text(habit.name)
                            .font(Theme.Typography.title2)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        
                        Text("Pause streak protection")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    
                    Spacer()
                }
                .padding(Theme.Spacing.lg)
                .background(Theme.Colors.surfaceSecondary)
                .cornerRadius(Theme.Radii.lg)
                
                // Preset options
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    Text("Duration")
                        .font(Theme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: Theme.Spacing.sm) {
                        ForEach(presetOptions, id: \.0) { option in
                            DurationButton(
                                label: option.1,
                                isSelected: !useCustomDate && selectedDays == option.0
                            ) {
                                useCustomDate = false
                                selectedDays = option.0
                                Theme.Haptics.light()
                            }
                        }
                        
                        DurationButton(
                            label: "Custom",
                            isSelected: useCustomDate
                        ) {
                            useCustomDate = true
                            Theme.Haptics.light()
                        }
                    }
                    
                    // Custom date picker
                    if useCustomDate {
                        DatePicker(
                            "Return date",
                            selection: $customEndDate,
                            in: Date()...,
                            displayedComponents: .date
                        )
                        .datePickerStyle(.graphical)
                        .padding(Theme.Spacing.md)
                        .background(Theme.Colors.surfaceSecondary)
                        .cornerRadius(Theme.Radii.md)
                    }
                }
                
                // Info text
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: "shield.fill")
                            .foregroundStyle(Theme.Colors.secondary)
                        
                        Text("Your streak will be frozen and protected during this period.")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: "calendar.badge.clock")
                            .foregroundStyle(Theme.Colors.secondary)
                        
                        Text("The habit will automatically resume on the return date.")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                .padding(Theme.Spacing.lg)
                .background(Theme.Colors.secondaryLight.opacity(0.3))
                .cornerRadius(Theme.Radii.md)
                
                Spacer()
                
                // Action buttons
                HStack(spacing: Theme.Spacing.md) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.md)
                    .background(Theme.Colors.surfaceSecondary)
                    .cornerRadius(Theme.Radii.md)
                    
                    Button("Pause Habit") {
                        pauseHabit()
                    }
                    .font(Theme.Typography.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.md)
                    .background(Theme.Colors.secondary)
                    .cornerRadius(Theme.Radii.md)
                }
            }
            .padding(Theme.Spacing.xl)
            .navigationTitle("Pause Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func pauseHabit() {
        let endDate: Date
        if useCustomDate {
            endDate = customEndDate
        } else {
            endDate = Calendar.current.date(byAdding: .day, value: selectedDays, to: Date()) ?? Date()
        }
        
        let protection = Protection(habit: habit, type: .pause, startDate: Date(), endDate: endDate)
        modelContext.insert(protection)
        modelContext.saveSafely(contextDescription: "pause habit")
        
        Theme.Haptics.success()
        dismiss()
    }
}

// MARK: - Duration Button

struct DurationButton: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(Theme.Typography.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? .white : Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.md)
                .background(isSelected ? Theme.Colors.secondary : Theme.Colors.surfaceSecondary)
                .cornerRadius(Theme.Radii.md)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Habit.self, Protection.self, configurations: config)
    let habit = Habit(name: "Morning Exercise", emoji: "💪")
    
    PauseHabitSheet(habit: habit)
        .modelContainer(container)
}
