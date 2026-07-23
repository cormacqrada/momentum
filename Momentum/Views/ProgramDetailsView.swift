import SwiftUI
import SwiftData

// Timeline item types
enum TimelineItemType {
    case start
    case minorStep(habitName: String, date: Date)
    case milestone(Milestone)
    case complete
}

struct TimelineItem: Identifiable {
    let id = UUID()
    let type: TimelineItemType
    let order: Double // fractional ordering for minor steps
}

struct ProgramDetailsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allHabits: [Habit]
    
    let program: Program
    
    @State private var showEditSheet = false
    @State private var selectedMilestone: Milestone?
    
    private var milestones: [Milestone] {
        ProgramService.shared.sortedMilestones(program: program)
    }
    
    private var linkedHabits: [Habit] {
        ProgramService.shared.linkedHabits(program: program, allHabits: allHabits)
    }
    
    private var stats: ProgramStats {
        ProgramService.shared.programStats(program: program, habits: allHabits)
    }
    
    private var pendingCheckpoint: Milestone? {
        ProgramService.shared.firstPendingCheckpoint(program: program, habits: allHabits)
    }
    
    private var accentColor: Color {
        // Parse color from program or default purple
        if let hex = milestones.first?.color {
            return Color(hex: hex) ?? Color(red: 0.506, green: 0.549, blue: 0.973)
        }
        return Color(red: 0.506, green: 0.549, blue: 0.973)
    }
    
    private var activeIndex: Int? {
        milestones.firstIndex(where: { !$0.isCompleted })
    }
    
    // Build timeline with minor steps from habit completions
    // Only shows minor steps in the "active region" - between last completed milestone and next incomplete
    private var timelineItems: [TimelineItem] {
        var items: [TimelineItem] = []
        
        // START - always first (order -1)
        items.append(TimelineItem(type: .start, order: -1))
        
        // Get completions from linked habits, sorted chronologically
        let completions = linkedHabits.flatMap { habit in
            (habit.completions ?? []).map { completion in
                (habit: habit, completion: completion)
            }
        }.sorted { $0.completion.timestamp < $1.completion.timestamp }
        
        // Find the last completed milestone index (-1 if none completed yet)
        let lastCompletedIndex = milestones.lastIndex(where: { $0.isCompleted }) ?? -1
        
        // Build timeline with milestones
        for (index, milestone) in milestones.enumerated() {
            let milestoneOrder = Double(index) * 10
            
            // Determine if we should add minor steps before this milestone
            // Only in active region: after last completed, before next incomplete
            // Steps should appear AFTER the last completed milestone, not before
            if index == lastCompletedIndex + 1 && lastCompletedIndex >= 0 {
                // This is the next milestone after the last completed one
                // Add completions that happened BETWEEN last completed and now
                let lastCompleted = milestones[lastCompletedIndex]
                let startDate = lastCompleted.completedAt ?? program.createdAt
                
                // Only completions AFTER the last completed milestone date
                let activeCompletions = completions.filter { comp in
                    comp.completion.timestamp > startDate
                }
                
                for (i, comp) in activeCompletions.enumerated() {
                    // Place steps BETWEEN last completed (order = lastCompletedIndex * 10) and this milestone
                    let stepOrder = Double(lastCompletedIndex) * 10 + 1 + Double(i) * 0.5
                    items.append(TimelineItem(
                        type: .minorStep(habitName: comp.habit.name, date: comp.completion.timestamp),
                        order: stepOrder
                    ))
                }
            } else if lastCompletedIndex == -1 && index == 0 {
                // No milestones completed yet - add completions AFTER START, before first milestone
                // Only if the first milestone isn't completed
                if !milestone.isCompleted {
                    // Only completions after program creation
                    let recentCompletions = completions.filter { comp in
                        comp.completion.timestamp >= program.createdAt
                    }
                    
                    for (i, comp) in recentCompletions.enumerated() {
                        // Order between START (-1) and first milestone (0)
                        let stepOrder = -0.5 + Double(i) * 0.5
                        items.append(TimelineItem(
                            type: .minorStep(habitName: comp.habit.name, date: comp.completion.timestamp),
                            order: stepOrder
                        ))
                    }
                }
            }
            
            // Add the milestone
            items.append(TimelineItem(type: .milestone(milestone), order: milestoneOrder))
        }
        
        // COMPLETE if all milestones are done
        if milestones.allSatisfy({ $0.isCompleted }) {
            items.append(TimelineItem(type: .complete, order: Double(milestones.count) * 10))
        }
        
        return items.sorted { $0.order < $1.order }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Zone 2 - Program Header
            programHeader
            
            // Zone 3 - Checkpoint Prompt (conditional)
            if let checkpoint = pendingCheckpoint {
                checkpointPromptBanner(checkpoint)
            }
            
            // Zone 4 - Scrollable Path
            scrollablePath
        }
        .background(Theme.Colors.background)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showEditSheet = true
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.gray)
                }
            }
        }
        .sheet(item: $selectedMilestone) { milestone in
            MilestoneConfirmationSheet(
                milestone: milestone,
                accentColor: accentColor,
                onConfirm: {
                    confirmMilestone(milestone)
                },
                onUnmark: {
                    unmarkMilestone(milestone)
                },
                onSkip: {
                    skipMilestone(milestone)
                },
                onDelete: {
                    deleteMilestone(milestone)
                }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showEditSheet) {
            EditProgramSheet(program: program)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }
    
    // MARK: - Zone 2: Program Header
    
    private var programHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Element 1 - Program label row
            HStack(spacing: 4) {
                Text("PROGRAM")
                    .font(.system(size: 10, weight: .semibold))
                    .kerning(0.8)
                Text("·")
                Text("Books")
                    .font(.system(size: 10, weight: .semibold))
                    .kerning(0.8)
            }
            .foregroundStyle(accentColor)
            .padding(.bottom, 4)
            
            // Element 2 - Program title
            Text(program.title)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .padding(.bottom, 12)
            
            // Element 3 - Stats row
            HStack(spacing: 20) {
                // Left group - two stat stacks
                VStack(spacing: 2) {
                    Text("\(stats.completedMilestones)")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(accentColor)
                    Text("Books Done")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                VStack(spacing: 2) {
                    Text("\(stats.totalQuantityAccumulated)")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(accentColor)
                    Text("Pages Logged")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                
                Spacer()
                
                // Right group - progress bar
                VStack(alignment: .trailing, spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Theme.Colors.surfaceSecondary)
                                .frame(height: 5)
                            
                            RoundedRectangle(cornerRadius: 3)
                                .fill(accentColor)
                                .frame(width: geo.size.width * stats.progress, height: 5)
                        }
                    }
                    .frame(height: 5)
                    
                    Text("\(Int(stats.progress * 100))%")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .frame(width: 80)
            }
            .padding(.bottom, 14)
            
            // Element 4 - Linked habits row
            if !linkedHabits.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(linkedHabits) { habit in
                            HStack(spacing: 4) {
                                Image(systemName: habit.emoji ?? "target")
                                    .font(.system(size: 11))
                                Text(habit.name)
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Theme.Colors.surfaceSecondary)
                            .overlay(
                                Capsule()
                                    .stroke(Theme.Colors.textTertiary.opacity(0.3), lineWidth: 0.5)
                            )
                            .clipShape(Capsule())
                        }
                    }
                }
            }
        }
        .padding(.top, 16)
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
        .background(Theme.Colors.surface)
        .overlay(
            Rectangle()
                .fill(Theme.Colors.textTertiary.opacity(0.2))
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
    
    // MARK: - Zone 3b: Workout Detail Section
    
    /// Readable exercise lists for workout-domain programs. Returns nil for
    /// non-workout programs or when no linked habit carries exercise detail.
    private var workoutDetailSection: AnyView? {
        guard program.domainEnum == .workout else { return nil }
        let habitsWithDetail = linkedHabits.compactMap { habit -> (Habit, WorkoutDetail)? in
            guard let detail = habit.workoutDetail, !detail.exercises.isEmpty else { return nil }
            return (habit, detail)
        }
        guard !habitsWithDetail.isEmpty, let planDetail = program.workoutDetail, 
              !planDetail.exercises.isEmpty || planDetail.weeks != nil || planDetail.split != nil else {
            // Still render per-habit lists even without plan-level detail.
            return AnyView(workoutDetailBody(habitsWithDetail: habitsWithDetail, planDetail: nil))
        }
        return AnyView(workoutDetailBody(habitsWithDetail: habitsWithDetail, planDetail: planDetail))
    }
    
    @ViewBuilder
    private func workoutDetailBody(habitsWithDetail: [(Habit, WorkoutDetail)], planDetail: WorkoutDetail?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section label
            HStack(spacing: 4) {
                Text("WORKOUT")
                    .font(.system(size: 10, weight: .semibold))
                    .kerning(0.8)
                Text("·")
                Text("Exercises")
                    .font(.system(size: 10, weight: .semibold))
                    .kerning(0.8)
            }
            .foregroundStyle(accentColor)
            .padding(.horizontal, 20)
            
            // Plan-level overview (weeks/split) if present
            if let plan = planDetail, plan.weeks != nil || plan.split != nil {
                VStack(alignment: .leading, spacing: 2) {
                    if let weeks = plan.weeks {
                        Text("\(weeks)-week plan")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    if let split = plan.split {
                        Text(split.capitalized + " split")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                .padding(.horizontal, 20)
            }
            
            // Per-habit exercise lists
            ForEach(habitsWithDetail, id: \.0.id) { habit, detail in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: habit.emoji ?? "dumbbell.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(accentColor)
                        Text(habit.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    
                    ForEach(detail.exercises) { exercise in
                        exerciseRow(exercise)
                            .padding(.horizontal, 20)
                    }
                }
                .padding(.vertical, 8)
                .background(Theme.Colors.surface)
                .overlay(
                    Rectangle()
                        .fill(Theme.Colors.textTertiary.opacity(0.15))
                        .frame(height: 0.5),
                    alignment: .bottom
                )
            }
        }
    }
    
    @ViewBuilder
    private func exerciseRow(_ exercise: WorkoutDetail.Exercise) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(exercise.name)
                .font(Theme.Typography.footnote)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer(minLength: 4)
            // sets × reps
            Text(exerciseSummary(exercise))
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            // weight
            if let weight = exercise.weight, !weight.isEmpty {
                Text("·  \(weight)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            // rest
            if let rest = exercise.restSeconds, rest > 0 {
                Text("·  \(rest)s rest")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
        }
        .padding(.vertical, 3)
    }
    
    private func exerciseSummary(_ exercise: WorkoutDetail.Exercise) -> String {
        var parts: [String] = []
        if let sets = exercise.sets { parts.append("\(sets)") }
        if let reps = exercise.reps { parts.append("× \(reps)") }
        return parts.isEmpty ? "" : parts.joined(separator: " ")
    }
    
    // MARK: - Zone 3: Checkpoint Prompt Banner
    
    private func checkpointPromptBanner(_ milestone: Milestone) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color(red: 0.204, green: 0.827, blue: 0.6))
                .frame(width: 8, height: 8)
            
            Text(milestone.promptText ?? "Ready to mark this milestone complete?")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color(red: 0.165, green: 0.604, blue: 0.416))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Button {
                selectedMilestone = milestone
            } label: {
                Text("Mark done")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(red: 0.204, green: 0.827, blue: 0.6))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.9, green: 0.96, blue: 0.94))
                    .cornerRadius(8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(red: 0.94, green: 0.98, blue: 0.96))
        .overlay(
            Rectangle()
                .fill(Color(red: 0.8, green: 0.92, blue: 0.86))
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
    
    // MARK: - Zone 4: Scrollable Path
    
    private var scrollablePath: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    // Workout detail (exercise lists) for workout-domain
                    // programs. Readable list first — per-domain cards later.
                    if let workoutSection = workoutDetailSection {
                        workoutSection
                            .padding(.top, 16)
                            .padding(.bottom, 4)
                    }
                    
                    // Timeline items
                    ForEach(Array(timelineItems.enumerated()), id: \.element.id) { index, item in
                        VStack(spacing: 0) {
                            // Connector line (above item, except first)
                            if index > 0 {
                                shortConnectorLine(for: item.type)
                            }
                            
                            // Timeline item row
                            timelineItemRow(item, index: index)
                                .id(item.id)
                        }
                    }
                    
                    Spacer().frame(height: 60)
                }
            }
            .onAppear {
                if let firstIncomplete = timelineItems.first(where: {
                    if case .milestone(let m) = $0.type { return !m.isCompleted }
                    return false
                }) {
                    withAnimation(.spring(duration: 0.45)) {
                        proxy.scrollTo(firstIncomplete.id, anchor: .center)
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func shortConnectorLine(for type: TimelineItemType) -> some View {
        let isCompleted: Bool = {
            switch type {
            case .start, .complete:
                return false
            case .minorStep:
                return true
            case .milestone(let m):
                return m.isCompleted
            }
        }()
        
        Rectangle()
            .fill(isCompleted ? accentColor : Color(red: 0.85, green: 0.85, blue: 0.85))
            .frame(width: 2, height: 20)
    }
    
    @ViewBuilder
    private func timelineItemRow(_ item: TimelineItem, index: Int) -> some View {
        switch item.type {
        case .start:
            // START label
            HStack {
                Spacer()
                Text("START")
                    .font(.system(size: 11, weight: .bold))
                    .kerning(0.8)
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .background(accentColor.opacity(0.12))
                    .cornerRadius(20)
                Spacer()
            }
            .padding(.top, 24)
            .padding(.bottom, 4)
            
        case .minorStep(let habitName, let date):
            // Small minor step indicator
            HStack(spacing: 0) {
                Spacer()
                
                HStack(spacing: 6) {
                    // Small dot
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                    
                    // Habit name
                    Text(habitName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(accentColor.opacity(0.8))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(accentColor.opacity(0.08))
                .cornerRadius(12)
                
                Spacer()
            }
            .padding(.vertical, 2)
            
        case .milestone(let milestone):
            // Milestone node
            let milestoneIndex = milestones.firstIndex(where: { $0.id == milestone.id }) ?? 0
            NodeRowView(
                milestone: milestone,
                index: milestoneIndex,
                accentColor: accentColor,
                isLocked: isNodeLocked(milestone: milestone, index: milestoneIndex),
                onTap: {
                    handleNodeTap(milestone, index: milestoneIndex)
                }
            )
            
        case .complete:
            // COMPLETE label
            HStack {
                Spacer()
                Text("COMPLETE")
                    .font(.system(size: 11, weight: .bold))
                    .kerning(0.8)
                    .foregroundStyle(Color(red: 0.957, green: 0.447, blue: 0.714))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.957, green: 0.447, blue: 0.714).opacity(0.12))
                    .cornerRadius(20)
                Spacer()
            }
            .padding(.top, 8)
        }
    }
    
    // MARK: - Helpers
    
    private func isNodeLocked(milestone: Milestone, index: Int) -> Bool {
        // Milestones can be completed out of order, so nothing is ever locked
        return false
    }
    
    private func handleNodeTap(_ milestone: Milestone, index: Int) {
        if milestone.nodeType == .auto { return }
        // Tapping any milestone (completed or not) opens the sheet
        selectedMilestone = milestone
    }
    
    private func confirmMilestone(_ milestone: Milestone) {
        withAnimation(.spring()) {
            milestone.isCompleted = true
            milestone.completedAt = Date()
        }
        modelContext.saveSafely(contextDescription: "confirm milestone")
        Theme.Haptics.success()
    }
    
    private func unmarkMilestone(_ milestone: Milestone) {
        withAnimation(.spring()) {
            milestone.isCompleted = false
            milestone.completedAt = nil
        }
        modelContext.saveSafely(contextDescription: "unmark milestone")
    }
    
    private func skipMilestone(_ milestone: Milestone) {
        withAnimation(.spring()) {
            milestone.isCompleted = true
            milestone.completedAt = Date()
        }
        modelContext.saveSafely(contextDescription: "skip milestone")
    }
    
    private func deleteMilestone(_ milestone: Milestone) {
        withAnimation(.spring()) {
            modelContext.delete(milestone)
        }
        modelContext.saveSafely(contextDescription: "delete milestone")
    }
}

// MARK: - Node Row View

struct NodeRowView: View {
    let milestone: Milestone
    let index: Int
    let accentColor: Color
    let isLocked: Bool
    let onTap: () -> Void
    
    private var isLeftSide: Bool { index % 2 == 0 }
    
    private var nodeState: NodeState {
        if milestone.isCompleted {
            if milestone.nodeType == .checkpoint || milestone.nodeType == .capstone {
                return .doneCheckpoint
            }
            return .done
        }
        if isLocked { return .locked }
        return .active
    }
    
    var body: some View {
        HStack(spacing: 0) {
            if isLeftSide {
                // Card on left, spacer on right
                nodeCard
                    .frame(width: 130)
                
                Spacer().frame(width: 12)
                
                // Centered bubble
                nodeBubble
                
                Spacer().frame(width: 12)
                
                // Spacer on right
                Color.clear
                    .frame(width: 130)
            } else {
                // Spacer on left, bubble centered, card on right
                Color.clear
                    .frame(width: 130)
                
                Spacer().frame(width: 12)
                
                // Centered bubble (same position)
                nodeBubble
                
                Spacer().frame(width: 12)
                
                // Card on right
                nodeCard
                    .frame(width: 130)
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
    
    // MARK: - Node Bubble
    
    @ViewBuilder
    private var nodeBubble: some View {
        ZStack {
            // Outer ring for active state
            if nodeState == .active {
                Circle()
                    .stroke(accentColor.opacity(0.25), lineWidth: 1.5)
                    .frame(width: 66, height: 66)
            }
            
            // Main bubble
            Circle()
                .fill(bubbleBackground)
                .overlay(
                    Circle()
                        .stroke(bubbleBorder, lineWidth: bubbleBorderWidth)
                )
                .frame(width: 54, height: 54)
            
            // Icon
            Image(systemName: bubbleIcon)
                .font(.system(size: bubbleIconSize, weight: .semibold))
                .foregroundStyle(bubbleIconColor)
        }
    }
    
    private var bubbleBackground: Color {
        switch nodeState {
        case .done:
            return accentColor
        case .doneCheckpoint:
            return Theme.Colors.success.opacity(0.15)
        case .active:
            return Theme.Colors.surfaceSecondary
        case .locked:
            return Theme.Colors.surfaceSecondary
        }
    }
    
    private var bubbleBorder: Color {
        switch nodeState {
        case .done:
            return .clear
        case .doneCheckpoint:
            return Theme.Colors.success
        case .active:
            return accentColor
        case .locked:
            return Theme.Colors.textTertiary
        }
    }
    
    private var bubbleBorderWidth: CGFloat {
        switch nodeState {
        case .done: return 0
        case .doneCheckpoint: return 2
        case .active: return 3
        case .locked: return 1.5
        }
    }
    
    private var bubbleIcon: String {
        if milestone.nodeType == .capstone && !milestone.isCompleted {
            return "star.fill"
        }
        switch nodeState {
        case .done, .doneCheckpoint: return "checkmark"
        case .active: return "circle.fill"
        case .locked: return "lock.fill"
        }
    }
    
    private var bubbleIconColor: Color {
        switch nodeState {
        case .done: return .white
        case .doneCheckpoint: return Theme.Colors.success
        case .active: return accentColor
        case .locked: return Theme.Colors.textTertiary
        }
    }
    
    private var bubbleIconSize: CGFloat {
        switch nodeState {
        case .done, .doneCheckpoint: return 18
        case .active: return 14
        case .locked: return 14
        }
    }
    
    // MARK: - Node Card
    
    @ViewBuilder
    private var nodeCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(milestone.nodeType.rawValue.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .kerning(0.6)
                .foregroundStyle(badgeTextColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(badgeBackgroundColor)
                .cornerRadius(20)
            
            Text(milestone.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(cardTitleColor)
                .lineLimit(2)
            
            Text(cardSublabel)
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(cardSublabelColor)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(cardBorderColor, lineWidth: 0.5)
        )
        .cornerRadius(12)
        .opacity(nodeState == .locked ? 0.4 : 1.0)
    }
    
    private var cardBackground: Color {
        switch nodeState {
        case .done:
            return Theme.Colors.surfaceSecondary
        case .doneCheckpoint:
            return Theme.Colors.success.opacity(0.1)
        case .active:
            return Theme.Colors.surface
        case .locked:
            return Theme.Colors.surfaceSecondary
        }
    }
    
    private var cardBorderColor: Color {
        switch nodeState {
        case .done, .locked:
            return Theme.Colors.textTertiary.opacity(0.3)
        case .doneCheckpoint:
            return Theme.Colors.success.opacity(0.5)
        case .active:
            return accentColor.opacity(0.3)
        }
    }
    
    private var cardTitleColor: Color {
        switch nodeState {
        case .done, .doneCheckpoint:
            return Theme.Colors.textSecondary
        case .active:
            return Theme.Colors.textPrimary
        case .locked:
            return Theme.Colors.textSecondary // More visible than textTertiary
        }
    }
    
    private var cardSublabel: String {
        switch nodeState {
        case .done:
            if let date = milestone.completedAt {
                return "Completed \(date.formatted(date: .abbreviated, time: .omitted))"
            }
            return "Completed"
        case .doneCheckpoint:
            if let date = milestone.completedAt {
                return "You confirmed · \(date.formatted(date: .abbreviated, time: .omitted))"
            }
            return "You confirmed"
        case .active:
            if milestone.nodeType == .auto {
                let remaining = milestone.triggerValue
                return "\(remaining) more to go"
            }
            return "Confirm when ready"
        case .locked:
            return "Locked"
        }
    }
    
    private var cardSublabelColor: Color {
        switch nodeState {
        case .done:
            return Theme.Colors.textSecondary
        case .doneCheckpoint:
            return Theme.Colors.success.opacity(0.8)
        case .active:
            return accentColor.opacity(0.8)
        case .locked:
            return Theme.Colors.textSecondary // More visible than textTertiary
        }
    }
    
    private var badgeTextColor: Color {
        switch nodeState {
        case .done, .active:
            return accentColor
        case .doneCheckpoint:
            return Theme.Colors.success
        case .locked:
            return Theme.Colors.textSecondary // More visible
        }
    }
    
    private var badgeBackgroundColor: Color {
        switch nodeState {
        case .done, .active:
            return accentColor.opacity(0.12)
        case .doneCheckpoint:
            return Theme.Colors.success.opacity(0.15)
        case .locked:
            return Theme.Colors.surfaceSecondary
        }
    }
}

// MARK: - Node State Enum

enum NodeState {
    case done
    case doneCheckpoint
    case active
    case locked
}

// MARK: - Milestone Confirmation Sheet

struct MilestoneConfirmationSheet: View {
    let milestone: Milestone
    let accentColor: Color
    let onConfirm: () -> Void
    let onUnmark: () -> Void
    let onSkip: () -> Void
    let onDelete: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirm = false
    
    private var isCapstone: Bool { milestone.nodeType == .capstone }
    
    private var completeColor: Color {
        isCapstone ? Color(red: 0.957, green: 0.447, blue: 0.714) : Theme.Colors.success
    }
    
    private var nodeLabel: String {
        switch milestone.nodeType {
        case .auto:       return "AUTO"
        case .checkpoint: return "CHECKPOINT"
        case .capstone:   return "CAPSTONE"
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Badge
            Text(nodeLabel)
                .font(.system(size: 10, weight: .semibold))
                .kerning(0.8)
                .foregroundStyle(accentColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(accentColor.opacity(0.12))
                .cornerRadius(20)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 14)
            
            // Title
            Text(milestone.title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            
            // Details (if present)
            if let details = milestone.details, !details.isEmpty {
                Text(details)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.horizontal, 8)
            }
            
            // Completed date (when already done)
            if milestone.isCompleted, let date = milestone.completedAt {
                Text("Completed \(date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .padding(.top, 10)
            }
            
            Spacer()
            
            VStack(spacing: 10) {
                if milestone.isCompleted {
                    // Unmark
                    Button {
                        onUnmark()
                        dismiss()
                    } label: {
                        Label("Unmark as Complete", systemImage: "arrow.uturn.backward")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(Theme.Colors.surfaceSecondary)
                            .cornerRadius(12)
                    }
                } else {
                    // Complete
                    Button {
                        onConfirm()
                        dismiss()
                    } label: {
                        Label(isCapstone ? "Complete Program" : "Mark Complete", systemImage: "checkmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(completeColor)
                            .cornerRadius(12)
                    }
                    
                    // Skip
                    Button {
                        onSkip()
                        dismiss()
                    } label: {
                        Label("Skip", systemImage: "forward.fill")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Theme.Colors.surfaceSecondary)
                            .cornerRadius(10)
                    }
                }
                
                // Dismiss + Delete row
                HStack(spacing: 10) {
                    Button {
                        dismiss()
                    } label: {
                        Text(milestone.isCompleted ? "Done" : "Not yet")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                }
            }
        }
        .padding(24)
        .background(Color(.systemBackground))
        .confirmationDialog("Delete \"\(milestone.title)\"?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Milestone", role: .destructive) {
                onDelete()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This milestone will be permanently removed from the program.")
        }
    }
}

// MARK: - Array Safe Subscript

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#Preview {
    NavigationStack {
        ProgramDetailsView(program: Program(title: "Read 10 Books", goal: "Build a reading habit"))
    }
    .modelContainer(for: [Program.self, Milestone.self], inMemory: true)
}
