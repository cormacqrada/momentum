import SwiftUI
import SwiftData

struct ReflectView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Habit> { $0.archivedAt == nil }) private var habits: [Habit]
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.xl) {
                    // Header
                    headerView
                    
                    // Monthly Recap
                    MonthlyRecapCard(habits: habits)
                    
                    // This Week
                    WeeklyGridView(habits: habits)
                    
                    // By Habit
                    if !habits.isEmpty {
                        ByHabitSection(habits: habits)
                    }
                    
                    Spacer().frame(height: 100)
                }
                .padding(.horizontal, Theme.Spacing.lg)
            }
            .background(Theme.Colors.background)
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Reflect")
                .font(Theme.Typography.largeTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
            
            Text("Patterns, insights, and progress")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Spacing.md)
    }
}

// MARK: - Monthly Recap Card

struct MonthlyRecapCard: View {
    let habits: [Habit]
    
    private var monthlyStats: MonthlyStats {
        computeMonthlyStats()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            // Narrative
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                Text(monthlyStats.narrative)
                    .font(Theme.Typography.body)
                    .foregroundStyle(.white)
                    .lineSpacing(4)
            }
            
            // Stats
            HStack(spacing: Theme.Spacing.lg) {
                StatBadge(
                    value: "\(Int(monthlyStats.completionRate))%",
                    label: "Completion",
                    color: Theme.Colors.primary
                )
                
                StatBadge(
                    value: "\(monthlyStats.longestStreak)",
                    label: "Longest Streak",
                    color: Theme.Colors.secondary
                )
                
                StatBadge(
                    value: "\(monthlyStats.improvementCount)",
                    label: "Improved",
                    color: Theme.Colors.success
                )
            }
        }
// ... existing code ...
        .padding(Theme.Spacing.xl)
        .background(
            LinearGradient(
                colors: [Color(hex: "1A1A1A"), Color(hex: "3D3D3D")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(Theme.Radii.lg)
        .shadow(color: Theme.Shadows.lg, radius: 12, x: 0, y: 4)
    }
    
    // MARK: - Stats Computation
// ... existing code ...

    
    private func computeMonthlyStats() -> MonthlyStats {
        let calendar = Calendar.current
        let now = Date()
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now))!
        
        var totalCompletions = 0
        var totalPossible = 0
        var longestStreak = 0
        var improvedHabits = 0
        
        for habit in habits {
            let completions = (habit.completions ?? []).filter { $0.timestamp >= startOfMonth }
            totalCompletions += completions.count
            
            // Estimate possible days (simplified)
            let daysInMonth = calendar.dateComponents([.day], from: startOfMonth, to: now).day ?? 1
            totalPossible += daysInMonth
            
            // Streak
            let streakInfo = StreakService.shared.computeStreak(
                habit: habit,
                completions: habit.completions ?? [],
                protections: habit.protections ?? []
            )
            longestStreak = max(longestStreak, streakInfo.currentStreak)
            
            // Improvement (simplified: positive trajectory)
            if streakInfo.trajectory == .rising {
                improvedHabits += 1
            }
        }
        
        let completionRate = totalPossible > 0 ? (Double(totalCompletions) / Double(totalPossible)) * 100 : 0
        
        // Generate narrative
        let narrative = generateNarrative(
            completionRate: completionRate,
            longestStreak: longestStreak,
            improvementCount: improvedHabits
        )
        
        return MonthlyStats(
            narrative: narrative,
            completionRate: completionRate,
            longestStreak: longestStreak,
            improvementCount: improvedHabits
        )
    }
    
    private func generateNarrative(completionRate: Double, longestStreak: Int, improvementCount: Int) -> String {
        if completionRate >= 80 {
            return "Outstanding month! You've maintained an \(Int(completionRate))% completion rate with consistency that's building real momentum. Your \(longestStreak)-day streak is proof of your commitment."
        } else if completionRate >= 60 {
            return "Great progress this month. At \(Int(completionRate))% completion, you're building solid habits. Keep the momentum going with your \(improvementCount) improving habits."
        } else if completionRate >= 40 {
            return "You're on the right track. With \(Int(completionRate))% completion, every completed day counts. Focus on consistency over perfection."
        } else {
            return "Every journey starts somewhere. This month, you've taken the first steps. Small, consistent actions will build the momentum you're looking for."
        }
    }
}

struct MonthlyStats {
    let narrative: String
    let completionRate: Double
    let longestStreak: Int
    let improvementCount: Int
}

// MARK: - Stat Badge

struct StatBadge: View {
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: Theme.Spacing.xxs) {
            Text(value)
                .font(Theme.Typography.title3)
                .fontWeight(.bold)
                .foregroundStyle(.white)
            
            Text(label)
                .font(Theme.Typography.caption2)
                .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Weekly Grid View

struct WeeklyGridView: View {
    let habits: [Habit]
    
    private var weekDays: [Date] {
        let calendar = Calendar.current
        let today = Date()
        let startOfWeek = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today))!
        
        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: startOfWeek)
        }
    }
    
    private func completionsForDate(_ date: Date) -> Int {
        habits.reduce(0) { total, habit in
            let completions = (habit.completions ?? []).filter {
                Calendar.current.isDate($0.timestamp, inSameDayAs: date)
            }
            return total + completions.count
        }
    }
    
    private var weeklyCompletionRate: Double {
        let completed = weekDays.reduce(0) { $0 + completionsForDate($1) }
        let total = habits.count * 7
        return total > 0 ? Double(completed) / Double(total) * 100 : 0
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            // Header with score
            HStack {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("This Week")
                        .font(Theme.Typography.title3)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    
                    Text("Daily habit completion")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                
                Spacer()
                
                // Score
                ZStack {
                    Circle()
                        .stroke(Theme.Colors.textTertiary.opacity(0.2), lineWidth: 3)
                        .frame(width: 48, height: 48)
                    
                    Circle()
                        .trim(from: 0, to: weeklyCompletionRate / 100)
                        .stroke(Theme.Colors.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: 48, height: 48)
                        .rotationEffect(.degrees(-90))
                    
                    Text("\(Int(weeklyCompletionRate))%")
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
            }
            
            // Day grid
            HStack(spacing: Theme.Spacing.sm) {
                ForEach(weekDays, id: \.self) { date in
                    DayColumn(
                        date: date,
                        habitCount: habits.count,
                        completions: completionsForDate(date)
                    )
                }
            }
        }
        .padding(Theme.Spacing.lg)
        .background(Theme.Colors.card)
        .cornerRadius(Theme.Radii.lg)
        .shadow(color: Theme.Shadows.md, radius: 8, x: 0, y: 2)
    }
}

// MARK: - Day Column

struct DayColumn: View {
    let date: Date
    let habitCount: Int
    let completions: Int
    
    private var dayName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }
    
    private var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }
    
    var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Text(dayName)
                .font(Theme.Typography.caption2)
                .foregroundStyle(isToday ? Theme.Colors.primary : Theme.Colors.textTertiary)
                .fontWeight(isToday ? .semibold : .regular)
            
            // Habit dots
            VStack(spacing: Theme.Spacing.xxs) {
                ForEach(0..<min(habitCount, 5), id: \.self) { index in
                    Circle()
                        .fill(index < completions ? Theme.Colors.primary : Theme.Colors.contributionMissed)
                        .frame(width: 8, height: 8)
                }
                
                if habitCount > 5 {
                    Text("+\(habitCount - 5)")
                        .font(.system(size: 8))
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.sm)
        .background(isToday ? Theme.Colors.primaryLight : Color.clear)
        .cornerRadius(Theme.Radii.sm)
    }
}

// MARK: - By Habit Section

struct ByHabitSection: View {
    let habits: [Habit]
    
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("By Habit")
                .font(Theme.Typography.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
            
            LazyVStack(spacing: Theme.Spacing.lg) {
                ForEach(habits) { habit in
                    HabitInsightCard(habit: habit)
                }
            }
        }
    }
}

// MARK: - Habit Insight Card

struct HabitInsightCard: View {
    let habit: Habit
    
    private var completions: [Completion] {
        habit.completions ?? []
    }
    
    private var streakInfo: StreakInfo {
        StreakService.shared.computeStreak(
            habit: habit,
            completions: completions,
            protections: habit.protections ?? []
        )
    }
    
    private var insights: [String] {
        StreakService.shared.computeInsights(habit: habit, completions: completions)
    }
    
    private var contributionGraph: [[ContributionDay]] {
        StreakService.shared.generateContributionGraph(habit: habit, completions: completions)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            // Header
            HStack(spacing: Theme.Spacing.md) {
                // Icon with habit color on muted background
                ZStack {
                    Image(systemName: habit.emoji ?? "target")
                        .font(.system(size: 16))
                        .foregroundStyle(Color(hex: habit.color) ?? Theme.Colors.primary)
                }
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill((Color(hex: habit.color) ?? Theme.Colors.primary).opacity(0.15))
                )
                
                Text(habit.name)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                
                Spacer()
                
                // Streak badge
                HStack(spacing: Theme.Spacing.xxs) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(streakBadgeColor(for: streakInfo.currentStreak))
                    
                    Text("\(streakInfo.currentStreak)")
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(streakBadgeColor(for: streakInfo.currentStreak))
                }
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, Theme.Spacing.xs)
                .background(streakBadgeColor(for: streakInfo.currentStreak).opacity(0.15))
                .cornerRadius(Theme.Radii.full)
            }
            
            // Contribution graph - fixed width layout
            // Grid structure: rows = days of week, columns = weeks
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                // Week day labels
                VStack(spacing: Theme.Spacing.xxs) {
                    ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { day in
                        Text(day)
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .frame(width: 10, height: 10)
                    }
                }
                
                // Contribution grid with scroll
                // Each row is a day of week, each column is a week
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.xxs) {
                        ForEach(contributionGraph[0].indices, id: \.self) { weekIndex in
                            VStack(spacing: Theme.Spacing.xxs) {
                                ForEach(0..<7, id: \.self) { dayOfWeek in
                                    if weekIndex < contributionGraph[dayOfWeek].count {
                                        let day = contributionGraph[dayOfWeek][weekIndex]
                                        Circle()
                                            .fill(contributionColor(for: day.state))
                                            .frame(width: 10, height: 10)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .frame(height: 80)
            
            // Insight chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Spacing.sm) {
                    ForEach(insights, id: \.self) { insight in
                        InsightChip(text: insight)
                    }
                }
            }
            
            // Stats strip
            HStack(spacing: Theme.Spacing.md) {
                StatItem(label: "Current", value: "\(streakInfo.currentStreak)")
                StatItem(label: "Best", value: "\(streakInfo.bestStreak)")
                StatItem(
                    label: "30-Day",
                    value: "\(Int(StreakService.shared.compute30DayRate(completions: completions) * 100))%"
                )
                StatItem(label: "Total", value: "\(StreakService.shared.computeAllTimeCompletions(completions: completions))")
            }
        }
        .padding(Theme.Spacing.lg)
        .background(Theme.Colors.card)
        .cornerRadius(Theme.Radii.lg)
        .shadow(color: Theme.Shadows.md, radius: 8, x: 0, y: 2)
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
}

// MARK: - Insight Chip

struct InsightChip: View {
    let text: String
    
    var body: some View {
        Text(text)
            .font(Theme.Typography.caption)
            .foregroundStyle(Theme.Colors.textSecondary)
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, Theme.Spacing.xs)
            .background(Theme.Colors.surfaceSecondary)
            .cornerRadius(Theme.Radii.full)
    }
}

#Preview {
    ReflectView()
        .modelContainer(for: [Habit.self, Completion.self], inMemory: true)
}
