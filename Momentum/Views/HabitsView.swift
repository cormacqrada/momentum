import SwiftUI
import SwiftData

enum HabitsViewMode: String, CaseIterable {
    case today
    case week
    case month
    
    var title: String {
        switch self {
        case .today: return "Today"
        case .week: return "Week"
        case .month: return "Month"
        }
    }
}

struct HabitsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Habit> { $0.archivedAt == nil }, sort: \Habit.sortOrder) private var habits: [Habit]
    
    @State private var showingAddHabit = false
    @State private var expandedHabitId: UUID?
    @State private var isReordering = false
    @State private var reorderSection: String? = nil
    @State private var viewMode: HabitsViewMode = .today
    @State private var selectedDate: Date = Date()
    
    private var dueTodayHabits: [Habit] {
        habits.filter { habit in
            let completions = habit.completions ?? []
            let protections = habit.protections ?? []
            let status = CadenceService.shared.evaluate(habit: habit, completions: completions, protections: protections)
            return status.isDueToday
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    
    private var availableHabits: [Habit] {
        habits.filter { habit in
            let completions = habit.completions ?? []
            let protections = habit.protections ?? []
            let status = CadenceService.shared.evaluate(habit: habit, completions: completions, protections: protections)
            return status.isAvailable && !status.isDueToday
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    
    private var pausedHabits: [Habit] {
        habits.filter { habit in
            (habit.protections ?? []).contains { $0.type == .pause && $0.isActive }
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.xl) {
                    // Header
                    headerView
                    
                    switch viewMode {
                    case .today:
                        // Due Today Section
                        if !dueTodayHabits.isEmpty {
                            HabitSectionView(
                                title: "Due Today",
                                subtitle: "\(dueTodayHabits.count) habits",
                                habits: dueTodayHabits,
                                expandedHabitId: $expandedHabitId,
                                onToggleExpand: { habitId in
                                    withAnimation(Theme.Animation.springBouncy) {
                                        expandedHabitId = expandedHabitId == habitId ? nil : habitId
                                    }
                                },
                                isReordering: $isReordering,
                                reorderSection: $reorderSection
                            )
                        }
                        
                        // Available Section
                        if !availableHabits.isEmpty {
                            HabitSectionView(
                                title: "Available",
                                subtitle: "Flexible cadence",
                                habits: availableHabits,
                                expandedHabitId: $expandedHabitId,
                                onToggleExpand: { habitId in
                                    withAnimation(Theme.Animation.springBouncy) {
                                        expandedHabitId = expandedHabitId == habitId ? nil : habitId
                                    }
                                },
                                isReordering: $isReordering,
                                reorderSection: $reorderSection
                            )
                        }
                        
                        // Paused Section
                        if !pausedHabits.isEmpty {
                            HabitSectionView(
                                title: "Paused",
                                subtitle: "\(pausedHabits.count) habits",
                                habits: pausedHabits,
                                expandedHabitId: $expandedHabitId,
                                onToggleExpand: { habitId in
                                    withAnimation(Theme.Animation.springBouncy) {
                                        expandedHabitId = expandedHabitId == habitId ? nil : habitId
                                    }
                                },
                                isReordering: $isReordering,
                                reorderSection: $reorderSection
                            )
                        }
                        
                    case .week:
                        WeekView(
                            habits: habits,
                            selectedDate: $selectedDate
                        )
                        
                    case .month:
                        MonthView(
                            habits: habits,
                            selectedDate: $selectedDate
                        )
                    }
                    
                    // Empty State
                    if habits.isEmpty {
                        emptyStateView
                    }
                    
                    Spacer().frame(height: 100) // Tab bar padding
                }
                .padding(.horizontal, Theme.Spacing.lg)
            }
            .background(Theme.Colors.background)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(HabitsViewMode.allCases, id: \.self) { mode in
                        Button {
                            withAnimation(Theme.Animation.springBouncy) {
                                viewMode = mode
                                // Only the Today list is today-locked; Week/Month
                                // preserve the selected date so you can navigate
                                // to a past day and back-fill completions.
                                if mode == .today {
                                    selectedDate = Date()
                                }
                            }
                        } label: {
                            HStack {
                                Text(mode.title)
                                if viewMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                        }
                    } label: {
                        Image(systemName: "calendar")
                            .font(.system(size: 20))
                            .foregroundStyle(viewMode == .today ? Theme.Colors.primary : Theme.Colors.textSecondary)
                    }
                    .buttonStyle(BouncyButton())
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddHabit = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(Theme.Colors.primary)
                    }
                    .buttonStyle(BouncyButton())
                }
            }
            .sheet(isPresented: $showingAddHabit) {
                AddHabitSheet()
                    .modelContext(modelContext)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }
    
    // MARK: - Header View
    
    private var headerView: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(Date().formatted(date: .complete, time: .omitted))
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
            
            Text("Your Habits")
                .font(Theme.Typography.largeTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Spacing.md)
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Spacer()
            
            Image(systemName: "sparkles")
                .font(.system(size: 60))
                .foregroundStyle(Theme.Colors.accent)
            
            VStack(spacing: Theme.Spacing.sm) {
                Text("Start Your Journey")
                    .font(Theme.Typography.title2)
                    .foregroundStyle(Theme.Colors.textPrimary)
                
                Text("Add your first habit to begin building consistency")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            Button {
                showingAddHabit = true
            } label: {
                Label("Add Habit", systemImage: "plus.circle.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Theme.Spacing.xl)
                    .padding(.vertical, Theme.Spacing.md)
                    .background(Theme.Colors.primary)
                    .cornerRadius(Theme.Radii.full)
            }
            .buttonStyle(BouncyButton())
            
            Spacer()
        }
        .frame(height: 400)
    }
}

// MARK: - Habit Section View

struct HabitSectionView: View {
    @Environment(\.modelContext) private var modelContext
    let title: String
    let subtitle: String
    let habits: [Habit]
    let targetDate: Date? // Optional date for retroactive completion
    @Binding var expandedHabitId: UUID?
    let onToggleExpand: (UUID) -> Void
    @Binding var isReordering: Bool
    @Binding var reorderSection: String?
    
    @State private var localHabits: [Habit] = []
    
    init(
        title: String,
        subtitle: String,
        habits: [Habit],
        targetDate: Date? = nil,
        expandedHabitId: Binding<UUID?>,
        onToggleExpand: @escaping (UUID) -> Void,
        isReordering: Binding<Bool>,
        reorderSection: Binding<String?>
    ) {
        self.title = title
        self.subtitle = subtitle
        self.habits = habits
        self.targetDate = targetDate
        self._expandedHabitId = expandedHabitId
        self.onToggleExpand = onToggleExpand
        self._isReordering = isReordering
        self._reorderSection = reorderSection
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(title)
                        .font(Theme.Typography.title3)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    
                    Text(subtitle)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                
                Spacer()
                
                if isReordering && reorderSection == title && habits.count > 1 {
                    Button("Done") {
                        saveReorder()
                        isReordering = false
                        reorderSection = nil
                    }
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.primary)
                }
            }
            
            if isReordering && reorderSection == title && habits.count > 1 {
                // Reorderable list
                List {
                    ForEach(localHabits) { habit in
                        HStack(spacing: Theme.Spacing.md) {
                            Image(systemName: habit.emoji ?? "target")
                                .font(.system(size: 16))
                                .foregroundStyle(Color(hex: habit.color) ?? Theme.Colors.primary)
                            
                            Text(habit.name)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Colors.textPrimary)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .onMove { source, destination in
                        localHabits.move(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.plain)
                .frame(height: CGFloat(localHabits.count * 60))
                .cornerRadius(Theme.Radii.lg)
            } else {
                LazyVStack(spacing: Theme.Spacing.md) {
                    ForEach(habits) { habit in
                        HabitCardView(
                            habit: habit,
                            isExpanded: expandedHabitId == habit.id,
                            onToggleExpand: { onToggleExpand(habit.id) },
                            onRearrange: habits.count > 1 ? {
                                isReordering = true
                                reorderSection = title
                            } : nil,
                            targetDate: targetDate
                        )
                    }
                }
            }
        }
        .onAppear {
            localHabits = habits
        }
        .onChange(of: habits) { _, newValue in
            localHabits = newValue
        }
    }
    
    private func saveReorder() {
        for (index, habit) in localHabits.enumerated() {
            habit.sortOrder = index
        }
        modelContext.saveSafely(contextDescription: "reorder habits")
        Theme.Haptics.success()
    }
}

#Preview {
    HabitsView()
        .modelContainer(for: [Habit.self, Completion.self, Protection.self], inMemory: true)
}
