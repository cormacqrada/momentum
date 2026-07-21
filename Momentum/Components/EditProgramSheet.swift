import SwiftUI
import SwiftData

struct EditProgramSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let program: Program
    
    @State private var title: String
    @State private var goal: String
    @State private var markdown: String
    @State private var selectedHabitIds: Set<UUID>
    @State private var showDeleteConfirmation = false
    
    @Query private var habits: [Habit]
    
    init(program: Program) {
        self.program = program
        _title = State(initialValue: program.title)
        _goal = State(initialValue: program.goal)
        _markdown = State(initialValue: "")
        _selectedHabitIds = State(initialValue: Set(program.linkedHabitIds))
    }
    
    private var parsedProgram: ParsedProgramWithHabits {
        let parsed = ImprovedMarkdownProgramParser.shared.parse(markdown, availableHabits: habits)
        // Auto-select habits found in markdown
        for habit in parsed.linkedHabits {
            if !selectedHabitIds.contains(habit.id) {
                selectedHabitIds.insert(habit.id)
            }
        }
        return parsed
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // Title and goal
                Section {
                    TextField("Program title", text: $title)
                        .font(Theme.Typography.body)
                    
                    TextField("Goal", text: $goal)
                        .font(Theme.Typography.body)
                } header: {
                    Text("Program Details")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Milestones (read-only display)
                Section {
                    if let milestones = program.milestones, !milestones.isEmpty {
                        ForEach(milestones.sorted { $0.order < $1.order }) { milestone in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(milestone.title)
                                        .font(Theme.Typography.subheadline)
                                        .foregroundStyle(Theme.Colors.textPrimary)
                                    
                                    Text(milestone.nodeType.rawValue.capitalized)
                                        .font(Theme.Typography.caption2)
                                        .foregroundStyle(Theme.Colors.textTertiary)
                                }
                                
                                Spacer()
                                
                                if milestone.isCompleted {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.Colors.success)
                                }
                            }
                        }
                    } else {
                        Text("No milestones")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                } header: {
                    Text("Milestones")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } footer: {
                    Text("To modify milestones, delete and recreate the program with new markdown.")
                        .font(Theme.Typography.caption2)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                
                // Linked habits
                Section {
                    if habits.isEmpty {
                        Text("No habits available")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    } else {
                        ForEach(habits) { habit in
                            Button {
                                if selectedHabitIds.contains(habit.id) {
                                    selectedHabitIds.remove(habit.id)
                                } else {
                                    selectedHabitIds.insert(habit.id)
                                }
                            } label: {
                                HStack {
                                    Image(systemName: habit.emoji ?? "target")
                                        .font(.system(size: 16))
                                        .foregroundStyle(.white)
                                        .frame(width: 28, height: 28)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(Color(hex: habit.color) ?? Theme.Colors.primary)
                                        )
                                    
                                    Text(habit.name)
                                        .font(Theme.Typography.subheadline)
                                        .foregroundStyle(Theme.Colors.textPrimary)
                                    
                                    Spacer()
                                    
                                    if selectedHabitIds.contains(habit.id) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Theme.Colors.success)
                                    } else {
                                        Image(systemName: "circle")
                                            .foregroundStyle(Theme.Colors.textTertiary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } header: {
                    Text("Linked Habits")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Stats
                Section {
                    LabeledContent("Milestones", value: "\(program.milestones?.filter { $0.isCompleted }.count ?? 0) / \(program.milestones?.count ?? 0)")
                    LabeledContent("Linked Habits", value: "\(program.linkedHabitIds.count)")
                    LabeledContent("Created", value: program.createdAt.formatted(date: .abbreviated, time: .omitted))
                } header: {
                    Text("Statistics")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Delete section
                Section {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            Text("Delete Program")
                            Spacer()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Edit Program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveProgram()
                    }
                    .font(Theme.Typography.headline)
                    .foregroundStyle(title.isEmpty ? Theme.Colors.textTertiary : Theme.Colors.primary)
                    .disabled(title.isEmpty)
                }
            }
            .alert("Delete Program?", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    deleteProgram()
                }
            } message: {
                Text("This will permanently delete this program and all its milestones. This action cannot be undone.")
            }
        }
    }
    
    private func saveProgram() {
        program.title = title
        program.goal = goal
        program.linkedHabitIds = Array(selectedHabitIds)
        
        modelContext.saveSafely(contextDescription: "save program")
        Theme.Haptics.success()
        dismiss()
    }
    
    private func deleteProgram() {
        modelContext.delete(program)
        modelContext.saveSafely(contextDescription: "delete program")
        Theme.Haptics.success()
        dismiss()
    }
}
