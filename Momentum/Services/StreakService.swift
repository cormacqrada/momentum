import Foundation

struct StreakInfo {
    let currentStreak: Int
    let bestStreak: Int
    let longestGap: Int
    let trajectory: Trajectory
    let strongestDay: DayOfWeek?
}

enum Trajectory: String {
    case rising = "Rising"
    case steady = "Steady"
    case declining = "Declining"
}

enum DayOfWeek: Int, CaseIterable {
    case sunday = 0
    case monday = 1
    case tuesday = 2
    case wednesday = 3
    case thursday = 4
    case friday = 5
    case saturday = 6
    
    var shortName: String {
        switch self {
        case .sunday: return "Sun"
        case .monday: return "Mon"
        case .tuesday: return "Tue"
        case .wednesday: return "Wed"
        case .thursday: return "Thu"
        case .friday: return "Fri"
        case .saturday: return "Sat"
        }
    }
}

struct ContributionDay {
    let date: Date
    let state: ContributionState
}

enum ContributionState {
    case completed
    case missed
    case notApplicable
    case future
}

class StreakService {
    static let shared = StreakService()
    private let calendar = Calendar.current
    
    // MARK: - Streak Computation
    
    func computeStreak(habit: Habit, completions: [Completion], protections: [Protection], asOf: Date = Date()) -> StreakInfo {
        let sortedCompletions = completions.sorted { $0.timestamp < $1.timestamp }
        let activeProtections = protections.filter { $0.isActive }
        
        let currentStreak = computeCurrentStreak(
            habit: habit,
            completions: sortedCompletions,
            protections: activeProtections,
            asOf: asOf
        )
        
        let bestStreak = computeBestStreak(
            habit: habit,
            completions: sortedCompletions,
            protections: protections
        )
        
        let longestGap = computeLongestGap(
            habit: habit,
            completions: sortedCompletions,
            protections: protections
        )
        
        let trajectory = computeTrajectory(
            habit: habit,
            completions: sortedCompletions
        )
        
        let strongestDay = computeStrongestDay(
            completions: sortedCompletions
        )
        
        return StreakInfo(
            currentStreak: currentStreak,
            bestStreak: bestStreak,
            longestGap: longestGap,
            trajectory: trajectory,
            strongestDay: strongestDay
        )
    }
    
    private func computeCurrentStreak(habit: Habit, completions: [Completion], protections: [Protection], asOf: Date) -> Int {
        let cadenceService = CadenceService.shared
        var streak = 0
        let currentDate = asOf
        
        // Check if completed on the as-of day
        let asOfCompletions = completions.filter { calendar.isDate($0.timestamp, inSameDayAs: asOf) }
        let status = cadenceService.evaluate(habit: habit, date: asOf, completions: completions, protections: protections)
        
        // For flexible cadences, check if target met
        if status.targetToday > 0 || status.targetWeek > 0 || status.targetMonth > 0 {
            let progress = status.targetToday > 0 ? status.progressToday >= status.targetToday :
                           status.targetWeek > 0 ? status.progressWeek >= status.targetWeek :
                           status.progressMonth >= status.targetMonth
            
            if !progress && !calendar.isDate(habit.createdAt, inSameDayAs: asOf) {
                return 0
            }
        } else if asOfCompletions.isEmpty && !calendar.isDate(habit.createdAt, inSameDayAs: asOf) {
            // For daily habits, must have completed on the as-of day
            return 0
        }
        
        // Count backwards from the as-of day
        let daysToCheck = 365 // Maximum streak length
        for dayOffset in 0..<daysToCheck {
            let checkDate = calendar.date(byAdding: .day, value: -dayOffset, to: currentDate)!
            
            // Skip if before habit creation
            if checkDate < calendar.startOfDay(for: habit.createdAt) {
                break
            }
            
            // Check if protected
            let isProtected = protections.contains { protection in
                protection.isActive &&
                checkDate >= calendar.startOfDay(for: protection.startDate) &&
                (protection.endDate == nil || calendar.isDate(checkDate, inSameDayAs: protection.endDate!))
            }
            
            if isProtected {
                streak += 1
                continue
            }
            
            // Check completion
            let dayCompletions = completions.filter {
                calendar.isDate($0.timestamp, inSameDayAs: checkDate)
            }
            
            if dayOffset == 0 {
                // As-of day: must be on track
                if status.targetToday > 0 {
                    if status.progressToday >= status.targetToday {
                        streak += 1
                    } else {
                        break
                    }
                } else if !asOfCompletions.isEmpty || calendar.isDate(habit.createdAt, inSameDayAs: asOf) {
                    streak += 1
                } else {
                    break
                }
            } else {
                // Past days: must have completion
                if !dayCompletions.isEmpty {
                    streak += 1
                } else {
                    break
                }
            }
        }
        
        return streak
    }
    
    private func computeBestStreak(habit: Habit, completions: [Completion], protections: [Protection]) -> Int {
        // Simplified: find longest consecutive days with completions
        let dates = completions.map { calendar.startOfDay(for: $0.timestamp) }
        let uniqueDates = Array(Set(dates)).sorted()
        
        guard !uniqueDates.isEmpty else { return 0 }
        
        var bestStreak = 0
        var currentStreak = 0
        
        for i in 0..<uniqueDates.count {
            if i == 0 {
                currentStreak = 1
            } else {
                let prevDate = uniqueDates[i - 1]
                let currDate = uniqueDates[i]
                let dayDiff = calendar.dateComponents([.day], from: prevDate, to: currDate).day ?? 0
                
                if dayDiff == 1 {
                    currentStreak += 1
                } else {
                    bestStreak = max(bestStreak, currentStreak)
                    currentStreak = 1
                }
            }
        }
        
        return max(bestStreak, currentStreak)
    }
    
    private func computeLongestGap(habit: Habit, completions: [Completion], protections: [Protection]) -> Int {
        let dates = completions.map { calendar.startOfDay(for: $0.timestamp) }
        let uniqueDates = Array(Set(dates)).sorted()
        
        var longestGap = 0
        
        guard uniqueDates.count > 1 else { return 0 }
        
        for i in 1..<uniqueDates.count {
            let prevDate = uniqueDates[i - 1]
            let currDate = uniqueDates[i]
            let dayDiff = calendar.dateComponents([.day], from: prevDate, to: currDate).day ?? 0
            
            longestGap = max(longestGap, dayDiff - 1)
        }
        
        return longestGap
    }
    
    private func computeTrajectory(habit: Habit, completions: [Completion]) -> Trajectory {
        let last30Days = completions.filter {
            let daysAgo = calendar.dateComponents([.day], from: $0.timestamp, to: Date()).day ?? 0
            return daysAgo <= 30
        }
        
        let last15Days = last30Days.filter {
            let daysAgo = calendar.dateComponents([.day], from: $0.timestamp, to: Date()).day ?? 0
            return daysAgo <= 15
        }
        
        let first15Days = last30Days.filter {
            let daysAgo = calendar.dateComponents([.day], from: $0.timestamp, to: Date()).day ?? 0
            return daysAgo > 15 && daysAgo <= 30
        }
        
        let recentCount = last15Days.count
        let earlierCount = first15Days.count
        
        if recentCount > earlierCount + 2 {
            return .rising
        } else if recentCount < earlierCount - 2 {
            return .declining
        } else {
            return .steady
        }
    }
    
    private func computeStrongestDay(completions: [Completion]) -> DayOfWeek? {
        var dayCounts: [DayOfWeek: Int] = [:]
        
        for completion in completions {
            let weekday = calendar.component(.weekday, from: completion.timestamp) - 1
            if let day = DayOfWeek(rawValue: weekday) {
                dayCounts[day, default: 0] += 1
            }
        }
        
        return dayCounts.max(by: { $0.value < $1.value })?.key
    }
    
    // MARK: - Contribution Graph Generation
    
    func generateContributionGraph(habit: Habit, completions: [Completion], weeks: Int = 13) -> [[ContributionDay]] {
        var grid: [[ContributionDay]] = []
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let creationDate = calendar.startOfDay(for: habit.createdAt)
        
        // Calculate days since creation
        let daysSinceCreation = calendar.dateComponents([.day], from: creationDate, to: today).day ?? 0
        let totalDays = daysSinceCreation + 1
        let totalWeeks = max(weeks, (totalDays + 6) / 7)
        
        // Find the day of week for creation date (0 = Sunday)
        let creationWeekday = calendar.component(.weekday, from: creationDate) - 1
        
        // Generate grid: each row is a day of week (Sun-Sat), each column is a week
        // We want creation date to appear in its proper weekday position
        for dayOfWeek in 0..<7 {
            var week: [ContributionDay] = []
            
            for weekOffset in 0..<totalWeeks {
                // Calculate the date for this cell
                // First week starts at creation date's week
                let daysFromCreation = weekOffset * 7 + (dayOfWeek - creationWeekday)
                let date = calendar.date(byAdding: .day, value: daysFromCreation, to: creationDate)!
                
                let state: ContributionState
                
                if date > today {
                    state = .future
                } else if date < creationDate {
                    state = .notApplicable
                } else {
                    let dayCompletions = completions.filter {
                        calendar.isDate($0.timestamp, inSameDayAs: date)
                    }
                    
                    if !dayCompletions.isEmpty {
                        state = .completed
                    } else {
                        // Check if this was a due day based on cadence
                        state = checkIfMissedDay(habit: habit, date: date, completions: completions) ? .missed : .notApplicable
                    }
                }
                
                week.append(ContributionDay(date: date, state: state))
            }
            
            grid.append(week)
        }
        
        return grid
    }
    
    private func checkIfMissedDay(habit: Habit, date: Date, completions: [Completion]) -> Bool {
        // Check if this date should have had a completion based on cadence
        switch habit.cadenceType {
        case .daily:
            return true
        case .specificDays:
            guard let days = habit.cadenceDays else { return false }
            let weekday = calendar.component(.weekday, from: date) - 1
            return days.contains(weekday)
        case .specificDate:
            guard let dayOfMonth = habit.cadenceDayOfMonth else { return false }
            let currentDay = calendar.component(.day, from: date)
            return currentDay == dayOfMonth
        case .oneTime:
            // Only the scheduled date is a due day; mark it missed if not done.
            guard let scheduled = habit.cadenceScheduledDate else { return false }
            return calendar.isDate(date, inSameDayAs: scheduled)
        default:
            return false
        }
    }
    
    // MARK: - Insights
    
    func computeInsights(habit: Habit, completions: [Completion]) -> [String] {
        let streakInfo = computeStreak(habit: habit, completions: completions, protections: habit.protections ?? [])
        
        var insights: [String] = []
        
        // Strongest day
        if let strongest = streakInfo.strongestDay {
            insights.append("Strongest day: \(strongest.shortName)")
        }
        
        // Longest gap
        if streakInfo.longestGap > 0 {
            insights.append("Longest gap: \(streakInfo.longestGap) days")
        }
        
        // Trajectory
        insights.append("\(streakInfo.trajectory.rawValue) trend")
        
        return insights
    }
    
    // MARK: - 30-Day Completion Rate
    
    func compute30DayRate(completions: [Completion]) -> Double {
        let last30Days = completions.filter {
            let daysAgo = calendar.dateComponents([.day], from: $0.timestamp, to: Date()).day ?? 0
            return daysAgo <= 30
        }
        
        return Double(last30Days.count) / 30.0
    }
    
    // MARK: - All-Time Completions
    
    func computeAllTimeCompletions(completions: [Completion]) -> Int {
        completions.reduce(0) { $0 + $1.quantity }
    }
}
