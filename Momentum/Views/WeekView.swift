import SwiftUI
import SwiftData

// Hashable wrapper for Date to use with scrollPosition
struct HashableDate: Hashable {
    let date: Date
    
    static func == (lhs: HashableDate, rhs: HashableDate) -> Bool {
        Calendar.current.isDate(lhs.date, inSameDayAs: rhs.date)
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(Calendar.current.startOfDay(for: date))
    }
}

struct WeekView: View {
    @Environment(\.modelContext) private var modelContext
    let habits: [Habit]
    @Binding var selectedDate: Date
    
    @State private var expandedHabitId: UUID?
    @State private var currentVisibleDate: Date = Date()
    @State private var scrollPosition: HashableDate?
    
    private let calendar = Calendar.current
    private let dayWidth: CGFloat = UIScreen.main.bounds.width - Theme.Spacing.lg * 2
    
    // Generate a range of dates centered around today
    private var visibleDates: [Date] {
        let today = Date()
        let startDate = calendar.date(byAdding: .day, value: -60, to: today)! // 60 days back
        return (0..<120).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: startDate)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Day header strip
            dayHeaderStrip
                .background(Theme.Colors.background)
            
            // Horizontally scrollable day columns (snaps)
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: Theme.Spacing.md) {
                        ForEach(visibleDates, id: \.self) { date in
                            DayColumnView(
                                habits: habits,
                                date: date,
                                isSelected: calendar.isDate(date, inSameDayAs: currentVisibleDate),
                                expandedHabitId: $expandedHabitId,
                                onSelectDate: {
                                    withAnimation(Theme.Animation.springBouncy) {
                                        selectedDate = date
                                        currentVisibleDate = date
                                    }
                                }
                            )
                            .frame(width: dayWidth)
                            .id(HashableDate(date: date))
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.lg)
                    .scrollTargetLayout()
                }
                .scrollPosition(id: $scrollPosition)
                .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
                .scrollIndicators(.hidden)
                .frame(maxHeight: .infinity)
                .onAppear {
                    currentVisibleDate = selectedDate
                    DispatchQueue.main.async {
                        scrollPosition = HashableDate(date: selectedDate)
                    }
                }
                .onChange(of: scrollPosition) { oldValue, newValue in
                    // Update currentVisibleDate when scroll position changes
                    if let newValue = newValue {
                        if !calendar.isDate(newValue.date, inSameDayAs: currentVisibleDate) {
                            withAnimation(.easeOut(duration: 0.15)) {
                                currentVisibleDate = newValue.date
                            }
                        }
                    }
                }
                .onChange(of: selectedDate) { _, newDate in
                    if !calendar.isDate(newDate, inSameDayAs: currentVisibleDate) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            currentVisibleDate = newDate
                        }
                    }
                    withAnimation(.easeInOut(duration: 0.25)) {
                        scrollPosition = HashableDate(date: newDate)
                    }
                }
            }
        }
    }
    
    // MARK: - Day Header Strip
    
    private var dayHeaderStrip: some View {
        HStack(spacing: Theme.Spacing.md) {
            // Previous 2 days
            ForEach(-2..<0, id: \.self) { offset in
                if let date = calendar.date(byAdding: .day, value: offset, to: currentVisibleDate) {
                    dayHeaderItem(date: date, isSelected: calendar.isDate(date, inSameDayAs: currentVisibleDate))
                }
            }
            
            // In-focus day (center, highlighted)
            dayHeaderItem(date: currentVisibleDate, isSelected: true)
            
            // Next 2 days
            ForEach(1...2, id: \.self) { offset in
                if let date = calendar.date(byAdding: .day, value: offset, to: currentVisibleDate) {
                    dayHeaderItem(date: date, isSelected: calendar.isDate(date, inSameDayAs: currentVisibleDate))
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.vertical, Theme.Spacing.sm)
        .background(Theme.Colors.background)
    }
    
    @ViewBuilder
    private func dayHeaderItem(date: Date, isSelected: Bool) -> some View {
        Button {
            withAnimation(Theme.Animation.springBouncy) {
                selectedDate = date
            }
        } label: {
            VStack(spacing: Theme.Spacing.xxs) {
                Text(dayName(for: date))
                    .font(Theme.Typography.caption)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(
                        isSelected
                            ? Theme.Colors.primary
                            : calendar.isDateInToday(date)
                                ? Theme.Colors.primary.opacity(0.7)
                                : Theme.Colors.textTertiary
                    )
                
                Text(dayNumber(for: date))
                    .font(isSelected ? Theme.Typography.headline : Theme.Typography.subheadline)
                    .fontWeight(isSelected ? .bold : .regular)
                    .foregroundStyle(
                        isSelected
                            ? Theme.Colors.primary
                            : calendar.isDateInToday(date)
                                ? Theme.Colors.primary
                                : Theme.Colors.textSecondary
                    )
                    .frame(width: 32, height: 32)
                    .background(
                        isSelected
                            ? Theme.Colors.primaryLight
                            : calendar.isDateInToday(date)
                                ? Theme.Colors.primary.opacity(0.1)
                                : Color.clear
                    )
                    .cornerRadius(Theme.Radii.full)
            }
            .frame(minWidth: 50)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Helpers
    
    private func dayName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }
    
    private func dayNumber(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }
}

// MARK: - Day Column View

struct DayColumnView: View {
    @Environment(\.modelContext) private var modelContext
    let habits: [Habit]
    let date: Date
    let isSelected: Bool
    @Binding var expandedHabitId: UUID?
    let onSelectDate: () -> Void
    
    private let calendar = Calendar.current
    
    private var isToday: Bool {
        calendar.isDateInToday(date)
    }
    
    private var isFuture: Bool {
        date > Date()
    }
    
    private var isPast: Bool {
        date < Date() && !isToday
    }
    
    private var dueHabits: [Habit] {
        habits.filter { habit in
            let completions = habit.completions ?? []
            let protections = habit.protections ?? []
            let status = CadenceService.shared.evaluate(
                habit: habit,
                date: date,
                completions: completions,
                protections: protections
            )
            return status.isDueToday
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    
    private var availableHabits: [Habit] {
        habits.filter { habit in
            let completions = habit.completions ?? []
            let protections = habit.protections ?? []
            let status = CadenceService.shared.evaluate(
                habit: habit,
                date: date,
                completions: completions,
                protections: protections
            )
            return status.isAvailable && !status.isDueToday
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            // Date header
            HStack {
                Text(formattedDate)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)
                
                Spacer()
                
                if isToday {
                    Text("Today")
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.primary)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(Theme.Colors.primaryLight)
                        .cornerRadius(Theme.Radii.full)
                } else if isFuture {
                    Text("Upcoming")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.accent)
                } else if isPast {
                    Text("Past")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
            .padding(.bottom, Theme.Spacing.xs)
            
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    if dueHabits.isEmpty && availableHabits.isEmpty {
                        // Empty state
                        VStack(spacing: Theme.Spacing.sm) {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 24))
                                .foregroundStyle(Theme.Colors.success)
                            
                            Text("No habits due")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xl)
                    } else {
                        // Due habits
                        if !dueHabits.isEmpty {
                            ForEach(dueHabits) { habit in
                                HabitCardView(
                                    habit: habit,
                                    isExpanded: expandedHabitId == habit.id,
                                    onToggleExpand: {
                                        withAnimation(Theme.Animation.springBouncy) {
                                            expandedHabitId = expandedHabitId == habit.id ? nil : habit.id
                                        }
                                    },
                                    onRearrange: nil,
                                    targetDate: date
                                )
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .trailing)),
                                    removal: .opacity
                                ))
                            }
                        }
                        
                        // Available habits
                        if !availableHabits.isEmpty {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                Text("Available")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.textTertiary)
                                
                                ForEach(availableHabits) { habit in
                                    HabitCardView(
                                        habit: habit,
                                        isExpanded: expandedHabitId == habit.id,
                                        onToggleExpand: {
                                            withAnimation(Theme.Animation.springBouncy) {
                                                expandedHabitId = expandedHabitId == habit.id ? nil : habit.id
                                            }
                                        },
                                        onRearrange: nil,
                                        targetDate: date
                                    )
                                    .transition(.asymmetric(
                                        insertion: .opacity.combined(with: .move(edge: .trailing)),
                                        removal: .opacity
                                    ))
                                }
                            }
                        }
                    }
                }
                .id(date) // Force re-render with transition when date changes
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.vertical, Theme.Spacing.md)
        .contentShape(Rectangle())
    }
    
    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}

#Preview {
    WeekView(habits: [], selectedDate: .constant(Date()))
        .modelContainer(for: [Habit.self, Completion.self], inMemory: true)
}
