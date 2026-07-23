import SwiftUI
import SwiftData

struct HabitCardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allPrograms: [Program]
    @Query private var allHabits: [Habit]
    
    let habit: Habit
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    let onRearrange: (() -> Void)?
    let targetDate: Date? // Optional date for retroactive completion (nil = today)
    
    // isPaused is now computed, not passed in
    
    @State private var isCompletedOnTargetDate: Bool = false
    @State private var showPauseSheet: Bool = false
    @State private var showEditSheet: Bool = false
    @State private var showFullScreenCelebration: Bool = false
    @State private var celebrationLevel: CelebrationService.CelebrationLevel = .everyday
    @State private var celebrationStreak: Int = 0
    
    private var completions: [Completion] {
        habit.completions ?? []
    }
    
    private var protections: [Protection] {
        habit.protections ?? []
    }
    
    private var effectiveDate: Date {
        targetDate ?? Date()
    }
    
    private var isPaused: Bool {
        protections.contains { $0.type == .pause && $0.isActive }
    }
    
    private var isSkippedOnTargetDate: Bool {
        protections.contains { p in
            p.type == .skip && CadenceService.shared.isProtectionActive(p, on: effectiveDate)
        }
    }
    
    // Unique ID for forcing refresh when protection state changes
    private var protectionStateId: String {
        let allProtections = protections.filter { $0.type == .pause || $0.type == .skip }
        let protectionString = allProtections.map { "\($0.id)-\($0.type.rawValue)-\($0.endDate?.timeIntervalSince1970 ?? -1)" }.joined(separator: ",")
        return "\(habit.id)-\(protectionString)" // Include habit ID to ensure uniqueness
    }
    
    private var streakInfo: StreakInfo {
        // Compute the streak as of the viewed day so historical back-tracking
        // reflects the selected date (today in the Today list).
        StreakService.shared.computeStreak(habit: habit, completions: completions, protections: protections, asOf: effectiveDate)
    }
    
    private var habitStatus: HabitStatus {
        CadenceService.shared.evaluate(habit: habit, date: effectiveDate, completions: completions, protections: protections)
    }
    
    private var contributionGraph: [[ContributionDay]] {
        StreakService.shared.generateContributionGraph(habit: habit, completions: completions)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Main card
            Button(action: onToggleExpand) {
                HStack(spacing: Theme.Spacing.md) {
                    // Icon with habit color icon on muted background
                    ZStack {
                        Image(systemName: habit.emoji ?? "target")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Color(hex: habit.color) ?? Theme.Colors.primary)
                    }
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radii.md)
                            .fill((Color(hex: habit.color) ?? Theme.Colors.primary).opacity(0.15))
                    )
                    
                    // Name and cadence
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text(habit.name)
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(1)
                        
                        Text(cadenceDescription)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    
                    Spacer()
                    
                    // Streak badge
                    streakBadge
                    
                    // Completion button
                    completionButton
                }
                .padding(Theme.Spacing.lg)
                .background(Theme.Colors.card)
            }
            .buttonStyle(.plain)
            
            // Contribution graph (expanded)
            if isExpanded {
                contributionGraphView
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95, anchor: .top)),
                        removal: .opacity
                    ))
            }
        }
        .cornerRadius(Theme.Radii.lg)
        .shadow(color: Theme.Shadows.md, radius: 8, x: 0, y: 2)
        .onAppear {
            checkCompletionOnTargetDate()
        }
        .onChange(of: targetDate) { _, _ in
            checkCompletionOnTargetDate()
        }
        .id(protectionStateId) // Force refresh when protection state changes
        .contextMenu {
            streakProtectionMenu
        }
        .sheet(isPresented: $showPauseSheet) {
            PauseHabitSheet(habit: habit)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showEditSheet) {
            EditHabitSheet(habit: habit)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showFullScreenCelebration) {
            CelebrationScreen(
                habit: habit,
                streak: celebrationStreak,
                level: celebrationLevel,
                onContinue: {}
            )
            .ignoresSafeArea()
        }
    }
    
    // MARK: - Streak Badge
    
    private var streakBadge: some View {
        HStack(spacing: Theme.Spacing.xxs) {
            if isPaused {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.Colors.warning)
            } else if isSkippedOnTargetDate {
                Image(systemName: "forward.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.Colors.accent)
            } else {
                Image(systemName: "flame.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(streakBadgeColor(for: streakInfo.currentStreak))
            }
            
            Text("\(streakInfo.currentStreak)")
                .font(Theme.Typography.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(streakBadgeColor(for: streakInfo.currentStreak))
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xs)
        .background(streakBadgeColor(for: streakInfo.currentStreak).opacity(0.15))
        .cornerRadius(Theme.Radii.full)
    }
    
    // MARK: - Completion Button
    
    private var completionButton: some View {
        Button {
            toggleCompletion()
        } label: {
            ZStack {
                Circle()
                    .stroke(
                        isCompletedOnTargetDate ? Theme.Colors.success : Theme.Colors.textTertiary,
                        lineWidth: 2
                    )
                    .frame(width: 28, height: 28)
                
                if isCompletedOnTargetDate {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.Colors.success)
                }
            }
            .scaleEffect(isCompletedOnTargetDate ? 1.1 : 1.0)
        }
        .buttonStyle(BouncyButton())
        .disabled(isPaused)
        .opacity(isPaused ? 0.5 : 1.0)
    }
    
    // MARK: - Contribution Graph View
    
    private var contributionGraphView: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Divider()
                .padding(.horizontal, Theme.Spacing.lg)
            
            // Contribution grid with day labels on left
            // Grid structure: rows = days of week, columns = weeks
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                // Week day labels (vertical)
                VStack(spacing: Theme.Spacing.xxs) {
                    ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { day in
                        Text(day)
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .frame(width: 10, height: 12)
                    }
                }
                
                // Contribution grid (scrollable horizontally)
                // Each row is a day of week, each column is a week
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.xs) {
                        ForEach(contributionGraph[0].indices, id: \.self) { weekIndex in
                            VStack(spacing: Theme.Spacing.xxs) {
                                ForEach(0..<7, id: \.self) { dayOfWeek in
                                    if weekIndex < contributionGraph[dayOfWeek].count {
                                        let day = contributionGraph[dayOfWeek][weekIndex]
                                        contributionDot(day: day)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
            
            // Stats strip
            statsStrip
        }
        .padding(.bottom, Theme.Spacing.lg)
        .background(Theme.Colors.card)
    }
    
    private func contributionDot(day: ContributionDay) -> some View {
        Circle()
            .fill(contributionColor(for: day.state))
            .frame(width: 12, height: 12)
    }
    
    private func contributionColor(for state: ContributionState) -> Color {
        let habitColor = Color(hex: habit.color) ?? Theme.Colors.primary
        switch state {
        case .completed:
            return habitColor
        case .missed:
            return habitColor.opacity(0.2)
        case .notApplicable, .future:
            return Theme.Colors.contributionNotApplicable
        }
    }
    
    // MARK: - Stats Strip
    
    private var statsStrip: some View {
        HStack(spacing: Theme.Spacing.lg) {
            StatItem(label: "Current", value: "\(streakInfo.currentStreak)")
            StatItem(label: "Best", value: "\(streakInfo.bestStreak)")
            StatItem(
                label: "30-Day",
                value: "\(Int(StreakService.shared.compute30DayRate(completions: completions) * 100))%"
            )
            StatItem(label: "Total", value: "\(StreakService.shared.computeAllTimeCompletions(completions: completions))")
        }
        .padding(.horizontal, Theme.Spacing.lg)
    }
    
    // MARK: - Streak Protection Menu
    
    @ViewBuilder
    private var streakProtectionMenu: some View {
        // Skip/Unskip only relevant for today
        if targetDate == nil {
            if isSkippedOnTargetDate {
                Button {
                    unskipToday()
                } label: {
                    Label("Don't Skip Today", systemImage: "arrow.uturn.backward")
                }
            } else {
                Button {
                    skipToday()
                } label: {
                    Label("Skip Today", systemImage: "forward.fill")
                }
            }
        }
        
        if isPaused {
            Button {
                unpauseHabit()
            } label: {
                Label("Unpause", systemImage: "play.circle")
            }
        } else {
            Button {
                showPauseSheet = true
            } label: {
                Label("Pause", systemImage: "pause.circle")
            }
        }
        
        Divider()

        Button {
            showEditSheet = true
        } label: {
            Label("Edit", systemImage: "pencil")
        }
        
        if let onRearrange = onRearrange {
            Button {
                onRearrange()
            } label: {
                Label("Rearrange", systemImage: "arrow.up.arrow.down")
            }
        }
        
        Button(role: .destructive) {
            archiveHabit()
        } label: {
            Label("Archive", systemImage: "archivebox")
        }
    }
    
    // MARK: - Helpers
    
    private var cadenceDescription: String {
        switch habit.cadenceType {
        case .daily:
            return "Every day"
        case .multiplePerDay:
            return "\(habit.cadenceConfig.frequency ?? 1)× per day"
        case .specificDays:
            let days = habit.cadenceConfig.days ?? []
            let dayNames = days.sorted().compactMap { DayOfWeek(rawValue: $0)?.shortName }
            return dayNames.joined(separator: ", ")
        case .timesPerWeek:
            return "\(habit.cadenceConfig.frequency ?? 1)× this week"
        case .timesPerMonth:
            return "\(habit.cadenceConfig.frequency ?? 1)× this month"
        case .specificDate:
            return "Day \(habit.cadenceConfig.dayOfMonth ?? 1) of each month"
        case .everyNDays:
            return "Every \(habit.cadenceConfig.intervalDays ?? 1) days"
        case .everyNMonths:
            return "Every \(habit.cadenceConfig.intervalMonths ?? 1) months"
        case .oneTime:
            if let scheduled = habit.cadenceScheduledDate {
                return "Once · \(scheduled.formatted(date: .abbreviated, time: .omitted))"
            }
            return "Once"
        }
    }
    
    private func checkCompletionOnTargetDate() {
        isCompletedOnTargetDate = completions.contains { Calendar.current.isDate($0.timestamp, inSameDayAs: effectiveDate) }
    }
    
    private func toggleCompletion() {
        if isCompletedOnTargetDate {
            // Remove completion for target date
            if let completion = completions.first(where: { Calendar.current.isDate($0.timestamp, inSameDayAs: effectiveDate) }) {
                modelContext.delete(completion)
                // Keep the in-memory relationship in sync immediately so the
                // card, streak, and graph reflect the removal without waiting
                // for a refetch.
                habit.completions?.removeAll { $0.id == completion.id }
                isCompletedOnTargetDate = false
                Theme.Haptics.light()
            }
        } else {
            // Add completion with target date timestamp
            let quantity = getCompletionQuantity()
            // Use targetDate if provided, otherwise use now
            let timestamp = targetDate ?? Date()
            let completion = Completion(habit: habit, timestamp: timestamp, quantity: quantity)
            modelContext.insert(completion)
            // Setting completion.habit in the init doesn't reliably populate
            // the inverse habit.completions array in the same event loop, so
            // the streak/graph/completion state would read stale data. Add it
            // idempotently here to guarantee consistency.
            if habit.completions == nil {
                habit.completions = [completion]
            } else if !(habit.completions?.contains(where: { $0.id == completion.id }) ?? false) {
                habit.completions?.append(completion)
            }
            isCompletedOnTargetDate = true
            
            // oneTime habits don't recur: once completed, auto-archive so they
            // don't linger in the Due Today list. They remain visible (archived)
            // and keep their completion history/streak for the scheduled day.
            if habit.cadenceType == .oneTime {
                habit.archivedAt = Date()
            }
            
            let isTodayCompletion = targetDate == nil || Calendar.current.isDateInToday(effectiveDate)
            if isTodayCompletion {
                // Today: update programs and celebrate.
                updateProgramMilestones()
                triggerCelebration()
            } else {
                // Historical back-fill: no celebration, give tactile confirmation.
                Theme.Haptics.light()
            }
        }
        
        modelContext.saveSafely(contextDescription: "toggle completion")
    }
    
    private func getCompletionQuantity() -> Int {
        return habit.quantityPerCompletion
    }
    
    private func updateProgramMilestones() {
        // Find programs this habit is linked to
        let linkedPrograms = allPrograms.filter { $0.linkedHabitIds.contains(habit.id) }
        
        print("=== Program Update Debug ===")
        print("Habit: \(habit.name) (\(habit.id))")
        print("Total programs: \(allPrograms.count)")
        print("Linked programs found: \(linkedPrograms.count)")
        
        for program in linkedPrograms {
            print("Program: \(program.title)")
            print("  - Linked habit IDs: \(program.linkedHabitIds)")
            print("  - Milestones: \(program.milestones?.count ?? 0)")
            
            // Check and unlock auto milestones
            ProgramService.shared.checkAutoMilestones(
                program: program,
                habits: allHabits,
                context: modelContext
            )
        }
    }
    
    private func triggerCelebration() {
        // Capture the post-completion streak once so the level and the
        // celebration screen show the same number.
        celebrationStreak = streakInfo.currentStreak
        celebrationLevel = CelebrationService.shared.celebrationLevel(for: celebrationStreak)
        
        // Show full-screen celebration
        showFullScreenCelebration = true
    }
    
    private func skipToday() {
        let protection = Protection(habit: habit, type: .skip, startDate: Date())
        modelContext.insert(protection)
        modelContext.saveSafely(contextDescription: "skip habit")
    }
    
    private func unskipToday() {
        // Find and remove today's skip protections
        let todaySkips = protections.filter { $0.type == .skip && Calendar.current.isDateInToday($0.startDate) }
        for protection in todaySkips {
            modelContext.delete(protection)
        }
        modelContext.saveSafely(contextDescription: "unskip habit")
        Theme.Haptics.success()
    }
    
    private func unpauseHabit() {
        // Find and remove active pause protections
        let activePauses = protections.filter { $0.type == .pause && $0.isActive }
        for protection in activePauses {
            protection.endDate = Date()
        }
        modelContext.saveSafely(contextDescription: "unpause habit")
        Theme.Haptics.success()
    }
    
    private func archiveHabit() {
        habit.archivedAt = Date()
        modelContext.saveSafely(contextDescription: "archive habit")
    }
}

// MARK: - Stat Item

struct StatItem: View {
    let label: String
    let value: String
    
    var body: some View {
        VStack(spacing: Theme.Spacing.xxs) {
            Text(value)
                .font(Theme.Typography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.Colors.textPrimary)
            
            Text(label)
                .font(Theme.Typography.caption2)
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    let container = try! ModelContainer(for: Habit.self, Completion.self, Protection.self)
    let habit = Habit(name: "Morning Exercise", emoji: "💪", cadenceType: .daily)
    
    HabitCardView(
        habit: habit,
        isExpanded: false,
        onToggleExpand: {},
        onRearrange: nil,
        targetDate: nil
    )
    .padding()
    .modelContainer(container)
}
