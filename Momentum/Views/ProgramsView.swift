import SwiftUI
import SwiftData

struct ProgramsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var programs: [Program]
    @Query private var habits: [Habit]
    
    @State private var showingAddProgram = false
    @State private var selectedProgram: Program?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.xl) {
                    // Header
                    headerView
                    
                    // Programs
                    if programs.isEmpty {
                        emptyStateView
                    } else {
                        LazyVStack(spacing: Theme.Spacing.lg) {
                            ForEach(programs) { program in
                                ProgramCardView(program: program, habits: habits)
                                    .onTapGesture {
                                        selectedProgram = program
                                    }
                            }
                        }
                    }
                    
                    Spacer().frame(height: 100)
                }
                .padding(.horizontal, Theme.Spacing.lg)
            }
            .background(Theme.Colors.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddProgram = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(Theme.Colors.primary)
                    }
                    .buttonStyle(BouncyButton())
                }
            }
            .sheet(isPresented: $showingAddProgram) {
                AddProgramSheet()
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .navigationDestination(item: $selectedProgram) { program in
                ProgramDetailsView(program: program)
            }
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Your Journey")
                .font(Theme.Typography.largeTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
            
            Text("Structured learning paths with milestones")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Spacing.md)
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Spacer()
            
            Image(systemName: "flag.badge.ellipsis")
                .font(.system(size: 60))
                .foregroundStyle(Theme.Colors.secondary)
            
            VStack(spacing: Theme.Spacing.sm) {
                Text("Start a Program")
                    .font(Theme.Typography.title2)
                    .foregroundStyle(Theme.Colors.textPrimary)
                
                Text("Create a structured learning path with milestones and linked habits")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            Button {
                showingAddProgram = true
            } label: {
                Label("Create Program", systemImage: "plus.circle.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Theme.Spacing.xl)
                    .padding(.vertical, Theme.Spacing.md)
                    .background(Theme.Colors.secondary)
                    .cornerRadius(Theme.Radii.full)
            }
            .buttonStyle(BouncyButton())
            
            Spacer()
        }
        .frame(height: 400)
    }
}

// MARK: - Program Card View

struct ProgramCardView: View {
    let program: Program
    let habits: [Habit]
    
    private var milestones: [Milestone] {
        (program.milestones ?? []).sorted { $0.order < $1.order }
    }
    
    private var completedMilestones: Int {
        milestones.filter { $0.isCompleted }.count
    }
    
    private var progress: Double {
        guard !milestones.isEmpty else { return 0 }
        return Double(completedMilestones) / Double(milestones.count)
    }
    
    // Count completions for habits linked to this program
    private var totalCompletions: Int {
        let linkedHabits = habits.filter { program.linkedHabitIds.contains($0.id) }
        return linkedHabits.reduce(0) { total, habit in
            total + (habit.completions?.count ?? 0)
        }
    }
    
    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            // Progress ring with milestone percentage
            ZStack {
                Circle()
                    .stroke(Theme.Colors.textTertiary.opacity(0.3), lineWidth: 4)
                    .frame(width: 48, height: 48)
                
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.Colors.secondary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 48, height: 48)
                    .rotationEffect(.degrees(-90))
                
                Text("\(Int(progress * 100))%")
                    .font(Theme.Typography.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            
            // Title, goal, and milestone progress
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(program.title)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                
                Text(program.goal)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                
                // Milestone progress indicator
                HStack(spacing: Theme.Spacing.xs) {
                    Text("\(completedMilestones)/\(milestones.count) milestones")
                        .font(Theme.Typography.caption2)
                        .foregroundStyle(Theme.Colors.textTertiary)
                    
                    if completedMilestones == milestones.count && !milestones.isEmpty {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.Colors.success)
                    }
                }
            }
            
            Spacer()
            
            // XP-style event count badge
            HStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.white)
                
                Text("\(totalCompletions)")
                    .font(Theme.Typography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(
                LinearGradient(
                    colors: [Color(hex: "6366F1"), Color(hex: "8B5CF6")],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(Theme.Radii.full)
            
            // Chevron indicating navigation
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .padding(Theme.Spacing.lg)
        .background(Theme.Colors.card)
        .cornerRadius(Theme.Radii.lg)
        .shadow(color: Theme.Shadows.md, radius: 8, x: 0, y: 2)
    }
}

// MARK: - Milestone Row

struct MilestoneRow: View {
    let milestone: Milestone
    
    @State private var showCompletion: Bool = false
    
    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            // Status indicator
            ZStack {
                Circle()
                    .stroke(milestone.isCompleted ? Theme.Colors.success : Theme.Colors.textTertiary.opacity(0.3), lineWidth: 2)
                    .frame(width: 24, height: 24)
                
                if milestone.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.Colors.success)
                }
            }
            
            // Title
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(milestone.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                
                if let details = milestone.details {
                    Text(details)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
            
            Spacer()
            
            // Trigger info
            if milestone.triggerType == .threshold {
                Text("\(milestone.triggerValue)×")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .contentShape(Rectangle())
        .onTapGesture {
            if !milestone.isCompleted && milestone.triggerType == .manual {
                withAnimation(Theme.Animation.springBouncy) {
                    milestone.isCompleted = true
                    milestone.completedAt = Date()
                }
                Theme.Haptics.success()
            }
        }
    }
}

// MARK: - Add Program Sheet

struct AddProgramSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var markdown: String = ""
    @State private var selectedHabitIds: Set<UUID> = []
    
    @Query private var habits: [Habit]
    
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
    
    private var canCreate: Bool {
        !parsedProgram.title.isEmpty && !parsedProgram.milestones.isEmpty
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.lg) {
                    // Markdown editor
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text("Program Markdown")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                        
                        TextEditor(text: $markdown)
                            .font(.system(size: 14, design: .monospaced))
                            .frame(height: 200)
                            .padding(Theme.Spacing.sm)
                            .background(Theme.Colors.card)
                            .cornerRadius(Theme.Radii.md)
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radii.md)
                                    .stroke(Theme.Colors.textTertiary.opacity(0.3), lineWidth: 1)
                            )
                    }
                    .padding(.horizontal, Theme.Spacing.lg)
                    
                    // Parsed preview
                    if !parsedProgram.title.isEmpty {
                        parsedPreviewSection
                    }
                    
                    // Linked habits selection
                    linkedHabitsSection
                }
                .padding(.vertical, Theme.Spacing.lg)
            }
            .background(Theme.Colors.background)
            .navigationTitle("New Program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Create") {
                        createProgram()
                    }
                    .disabled(!canCreate)
                }
            }
        }
    }
    
    // MARK: - Parsed Preview Section
    
    private var parsedPreviewSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            // Title and goal
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(parsedProgram.title)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                
                if !parsedProgram.goal.isEmpty {
                    Text(parsedProgram.goal)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                // Show linked habits count
                if !parsedProgram.linkedHabits.isEmpty {
                    Text("Links to: \(parsedProgram.linkedHabits.map { $0.name }.joined(separator: ", "))")
                        .font(Theme.Typography.caption2)
                        .foregroundStyle(Theme.Colors.success)
                }
            }
            
            // Milestones count
            if !parsedProgram.milestones.isEmpty {
                Text("\(parsedProgram.milestones.count) milestones parsed")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.success)
                
                // Milestone preview list
                VStack(spacing: Theme.Spacing.sm) {
                    ForEach(parsedProgram.milestones.indices, id: \.self) { index in
                        HStack(spacing: Theme.Spacing.sm) {
                            // Node type indicator
                            Circle()
                                .fill(nodeTypeColor(parsedProgram.milestones[index].nodeType))
                                .frame(width: 8, height: 8)
                            
                            Text(parsedProgram.milestones[index].title)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            
                            Spacer()
                            
                            // Type badge
                            Text(parsedProgram.milestones[index].nodeType.rawValue)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(nodeTypeColor(parsedProgram.milestones[index].nodeType))
                                .padding(.horizontal, Theme.Spacing.xs)
                                .padding(.vertical, 2)
                                .background(nodeTypeColor(parsedProgram.milestones[index].nodeType).opacity(0.15))
                                .cornerRadius(Theme.Radii.sm)
                        }
                    }
                }
                .padding(Theme.Spacing.md)
                .background(Theme.Colors.card)
                .cornerRadius(Theme.Radii.md)
            }
        }
        .padding(.horizontal, Theme.Spacing.lg)
    }
    
    // MARK: - Linked Habits Section
    
    private var linkedHabitsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Linked Habits")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .padding(.horizontal, Theme.Spacing.lg)
            
            if habits.isEmpty {
                Text("No habits available - create one first")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .padding(.horizontal, Theme.Spacing.lg)
            } else {
                VStack(spacing: Theme.Spacing.sm) {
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
                .padding(Theme.Spacing.md)
                .background(Theme.Colors.card)
                .cornerRadius(Theme.Radii.md)
                .padding(.horizontal, Theme.Spacing.lg)
            }
        }
    }
    
    // MARK: - Helpers
    
    private func nodeTypeColor(_ nodeType: MilestoneNodeType) -> Color {
        switch nodeType {
        case .auto:
            return Color(red: 0.506, green: 0.549, blue: 0.973) // Purple
        case .checkpoint:
            return Color(red: 0.298, green: 0.686, blue: 0.314) // Green
        case .capstone:
            return Color(red: 0.937, green: 0.365, blue: 0.565) // Pink
        }
    }
    
    private func createProgram() {
        print("=== Creating Program ===")
        print("Title: \(parsedProgram.title)")
        print("Milestones: \(parsedProgram.milestones.count)")
        print("Selected habit IDs: \(selectedHabitIds)")
        
        // Create program with manually selected habits
        var program = ImprovedMarkdownProgramParser.shared.createProgram(from: parsedProgram)
        program.linkedHabitIds = Array(selectedHabitIds)
        
        print("Program created with ID: \(program.id)")
        print("Program linkedHabitIds: \(program.linkedHabitIds)")
        
        modelContext.insert(program)
        modelContext.saveSafely(contextDescription: "create program")
        Theme.Haptics.success()
        dismiss()
    }
}

#Preview {
    ProgramsView()
        .modelContainer(for: [Program.self, Milestone.self], inMemory: true)
}
