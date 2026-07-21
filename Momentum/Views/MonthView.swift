import SwiftUI
import SwiftData

struct MonthView: View {
    @Environment(\.modelContext) private var modelContext
    let habits: [Habit]
    @Binding var selectedDate: Date
    
    @State private var currentMonth: Date = Date()
    @State private var expandedHabitId: UUID?
    
    private let calendar = Calendar.current
    
    var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            // Month navigation header
            monthNavigationHeader
            
            // Calendar grid
            calendarGrid
            
            // Selected day habits
            selectedDayHabits
        }
    }
    
    // MARK: - Month Navigation Header
    
    private var monthNavigationHeader: some View {
        HStack {
            Button {
                previousMonth()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            
            Spacer()
            
            Text(monthYearString)
                .font(Theme.Typography.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
            
            Spacer()
            
            Button {
                nextMonth()
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .padding(.horizontal, Theme.Spacing.md)
    }
    
    // MARK: - Calendar Grid
    
    private var calendarGrid: some View {
        VStack(spacing: Theme.Spacing.sm) {
            // Day of week headers
            HStack(spacing: Theme.Spacing.xs) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(Theme.Typography.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            
            // Calendar days
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.xs), count: 7), spacing: Theme.Spacing.xs) {
                ForEach(daysInMonth, id: \.self) { date in
                    if let date = date {
                        MonthDayCell(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            isToday: calendar.isDateInToday(date),
                            completionCount: completionsForDate(date),
                            totalHabits: habits.count,
                            onTap: {
                                withAnimation(Theme.Animation.springBouncy) {
                                    selectedDate = date
                                }
                            }
                        )
                    } else {
                        Color.clear
                            .frame(height: 44)
                    }
                }
            }
        }
        .padding(Theme.Spacing.lg)
        .background(Theme.Colors.card)
        .cornerRadius(Theme.Radii.lg)
        .shadow(color: Theme.Shadows.md, radius: 8, x: 0, y: 2)
    }
    
    // MARK: - Selected Day Habits
    
    private var selectedDayHabits: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack {
                Text(formattedSelectedDate)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                
                Spacer()
                
                if calendar.isDateInToday(selectedDate) {
                    Text("Today")
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.primary)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(Theme.Colors.primaryLight)
                        .cornerRadius(Theme.Radii.full)
                }
            }
            
            let dueHabits = habitsForDate(selectedDate, isDue: true)
            let availableHabits = habitsForDate(selectedDate, isDue: false)
            
            if dueHabits.isEmpty && availableHabits.isEmpty {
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
                            targetDate: selectedDate
                        )
                    }
                }
                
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
                                targetDate: selectedDate
                            )
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var weekdaySymbols: [String] {
        let formatter = DateFormatter()
        let symbols = formatter.shortWeekdaySymbols!
        return symbols.map { String($0.prefix(1)) }
    }
    
    private var monthYearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: currentMonth)
    }
    
    private var daysInMonth: [Date?] {
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: currentMonth))!
        let range = calendar.range(of: .day, in: .month, for: startOfMonth)!
        
        let firstWeekday = calendar.component(.weekday, from: startOfMonth)
        
        var days: [Date?] = Array(repeating: nil, count: firstWeekday - 1)
        
        for day in range {
            if let date = calendar.date(bySetting: .day, value: day, of: startOfMonth) {
                days.append(date)
            }
        }
        
        return days
    }
    
    private var formattedSelectedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: selectedDate)
    }
    
    // MARK: - Helper Methods
    
    private func completionsForDate(_ date: Date) -> Int {
        habits.reduce(0) { total, habit in
            let completions = (habit.completions ?? []).filter {
                calendar.isDate($0.timestamp, inSameDayAs: date)
            }
            return total + completions.count
        }
    }
    
    private func habitsForDate(_ date: Date, isDue: Bool) -> [Habit] {
        habits.filter { habit in
            let completions = habit.completions ?? []
            let protections = habit.protections ?? []
            let status = CadenceService.shared.evaluate(
                habit: habit,
                date: date,
                completions: completions,
                protections: protections
            )
            if isDue {
                return status.isDueToday
            } else {
                return status.isAvailable && !status.isDueToday
            }
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    
    private func previousMonth() {
        if let newMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth) {
            withAnimation(Theme.Animation.springSnappy) {
                currentMonth = newMonth
            }
        }
    }
    
    private func nextMonth() {
        if let newMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth) {
            withAnimation(Theme.Animation.springSnappy) {
                currentMonth = newMonth
            }
        }
    }
}

// MARK: - Month Day Cell

struct MonthDayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let completionCount: Int
    let totalHabits: Int
    let onTap: () -> Void
    
    private let calendar = Calendar.current
    
    private var hasCompletions: Bool {
        completionCount > 0
    }
    
    private var completionFraction: Double {
        guard totalHabits > 0 else { return 0 }
        return Double(completionCount) / Double(totalHabits)
    }
    
    var body: some View {
        Button(action: onTap) {
            ZStack {
                // Background
                if isSelected {
                    Circle()
                        .fill(Theme.Colors.primary)
                        .frame(width: 44, height: 44)
                } else if isToday {
                    Circle()
                        .stroke(Theme.Colors.primary, lineWidth: 1.5)
                        .frame(width: 44, height: 44)
                }
                
                // Completion indicator ring
                if hasCompletions && !isSelected {
                    Circle()
                        .trim(from: 0, to: completionFraction)
                        .stroke(Theme.Colors.success, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 40, height: 40)
                        .rotationEffect(.degrees(-90))
                }
                
                // Day number
                Text("\(calendar.component(.day, from: date))")
                    .font(Theme.Typography.caption)
                    .fontWeight(isSelected || isToday ? .semibold : .regular)
                    .foregroundStyle(
                        isSelected
                            ? .white
                            : isToday
                                ? Theme.Colors.primary
                                : Theme.Colors.textPrimary
                    )
            }
            .frame(height: 44)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    MonthView(habits: [], selectedDate: .constant(Date()))
        .modelContainer(for: [Habit.self, Completion.self], inMemory: true)
}
