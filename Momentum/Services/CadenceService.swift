import Foundation

struct HabitStatus {
    let isDueToday: Bool
    let isAvailable: Bool
    let progressToday: Int
    let targetToday: Int
    let progressWeek: Int
    let targetWeek: Int
    let progressMonth: Int
    let targetMonth: Int
    let nextDueDate: Date?
}

class CadenceService {
    static let shared = CadenceService()
    private let calendar = Calendar.current
    
    // MARK: - Habit Status Evaluation
    
    /// Evaluate habit status for today (default behavior)
    func evaluate(habit: Habit, completions: [Completion], protections: [Protection]) -> HabitStatus {
        return evaluate(habit: habit, date: Date(), completions: completions, protections: protections)
    }
    
    /// Evaluate habit status for a specific date
    func evaluate(habit: Habit, date: Date, completions: [Completion], protections: [Protection]) -> HabitStatus {
        // Only pause protections block the habit from being due/available
        let activePauseProtection = protections.first { p in
            p.type == .pause && isProtectionActive(p, on: date)
        }
        
        let isDueOnDate = !isHabitArchivedBefore(habit: habit, date: date) && activePauseProtection == nil && checkIsDueOn(habit: habit, date: date)
        let isAvailableOnDate = !isHabitArchivedBefore(habit: habit, date: date) && activePauseProtection == nil && checkIsAvailable(habit: habit, date: date)
        
        let progressOnDate = completions.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }.reduce(0) { $0 + $1.quantity }
        let targetOnDate = getTargetForDate(habit: habit, date: date)
        
        let progressWeek = completions.filter { isInWeek($0.timestamp, containing: date) }.reduce(0) { $0 + $1.quantity }
        let targetWeek = getTargetWeek(habit: habit)
        
        let progressMonth = completions.filter { isInMonth($0.timestamp, containing: date) }.reduce(0) { $0 + $1.quantity }
        let targetMonth = getTargetMonth(habit: habit)
        
        let nextDueDate = computeNextDueDate(habit: habit, completions: completions)
        
        return HabitStatus(
            isDueToday: isDueOnDate,
            isAvailable: isAvailableOnDate,
            progressToday: progressOnDate,
            targetToday: targetOnDate,
            progressWeek: progressWeek,
            targetWeek: targetWeek,
            progressMonth: progressMonth,
            targetMonth: targetMonth,
            nextDueDate: nextDueDate
        )
    }
    
    /// Check if a habit was valid (created) before or on a given date
    private func isHabitArchivedBefore(habit: Habit, date: Date) -> Bool {
        guard let archivedAt = habit.archivedAt else { return false }
        return calendar.compare(archivedAt, to: date, toGranularity: .day) != .orderedDescending
    }
    
    /// Check if a protection was active on a specific date
    public func isProtectionActive(_ protection: Protection, on date: Date) -> Bool {
        let startDate = calendar.startOfDay(for: protection.startDate)
        let checkDate = calendar.startOfDay(for: date)
        
        if let endDate = protection.endDate {
            let end = calendar.startOfDay(for: endDate)
            return checkDate >= startDate && checkDate <= end
        } else {
            return checkDate == startDate
        }
    }
    
    // MARK: - Due On Date Check
    
    private func checkIsDueOn(habit: Habit, date: Date) -> Bool {
        switch habit.cadenceType {
        case .daily:
            return true
            
        case .multiplePerDay:
            return true
            
        case .specificDays:
            guard let days = habit.cadenceConfig.days else { return false }
            let weekday = calendar.component(.weekday, from: date) - 1 // 0 = Sunday
            return days.contains(weekday)
            
        case .timesPerWeek:
            return false // Appears in "Available" section
            
        case .timesPerMonth:
            return false // Appears in "Available" section
            
        case .specificDate:
            guard let dayOfMonth = habit.cadenceConfig.dayOfMonth else { return false }
            let currentDay = calendar.component(.day, from: date)
            return currentDay == dayOfMonth
            
        case .everyNDays:
            return false // Calculated from last completion
        
        case .everyNMonths:
            return false // Calculated from last completion
        
        case .oneTime:
            // Due ONLY on the scheduled date — not available on other days.
            guard let scheduled = habit.cadenceScheduledDate else { return false }
            return calendar.isDate(date, inSameDayAs: scheduled)
        }
    }
    
    // MARK: - Available Check (for flexible cadences)
    
    private func checkIsAvailable(habit: Habit, date: Date) -> Bool {
        switch habit.cadenceType {
        case .timesPerWeek:
            return true
        case .timesPerMonth:
            return true
        case .everyNDays:
            return true
        case .everyNMonths:
            return true
        case .oneTime:
            // oneTime is due on a single date (not a flexible cadence). It is
            // only ever "due" (handled in checkIsDueOn), never "available" on
            // other days, so it does not appear in the Available section.
            return false
        default:
            return false
        }
    }
    
    // MARK: - Target Calculations
    
    private func getTargetForDate(habit: Habit, date: Date) -> Int {
        switch habit.cadenceType {
        case .daily:
            return 1
        case .multiplePerDay:
            return habit.cadenceConfig.frequency ?? 1
        case .specificDays:
            let weekday = calendar.component(.weekday, from: date) - 1
            return habit.cadenceConfig.days?.contains(weekday) == true ? 1 : 0
        case .specificDate:
            let currentDay = calendar.component(.day, from: date)
            return habit.cadenceConfig.dayOfMonth == currentDay ? 1 : 0
        case .oneTime:
            // Target is 1 on the scheduled date, 0 on every other day.
            guard let scheduled = habit.cadenceScheduledDate else { return 0 }
            return calendar.isDate(date, inSameDayAs: scheduled) ? 1 : 0
        default:
            return 0
        }
    }
    
    private func getTargetToday(habit: Habit) -> Int {
        return getTargetForDate(habit: habit, date: Date())
    }
    
    private func getTargetWeek(habit: Habit) -> Int {
        switch habit.cadenceType {
        case .timesPerWeek:
            return habit.cadenceConfig.frequency ?? 1
        case .specificDays:
            return habit.cadenceConfig.days?.count ?? 0
        default:
            return 0
        }
    }
    
    private func getTargetMonth(habit: Habit) -> Int {
        switch habit.cadenceType {
        case .timesPerMonth:
            return habit.cadenceConfig.frequency ?? 1
        case .specificDate:
            return 1
        case .everyNDays:
            let daysInMonth = calendar.range(of: .day, in: .month, for: Date())?.count ?? 30
            let interval = habit.cadenceConfig.intervalDays ?? 1
            return daysInMonth / interval
        case .everyNMonths:
            return 1 // Due once per interval
        default:
            return 0
        }
    }
    
    // MARK: - Next Due Date
    
    private func computeNextDueDate(habit: Habit, completions: [Completion]) -> Date? {
        switch habit.cadenceType {
        case .daily:
            if let lastCompletion = completions.sorted(by: { $0.timestamp > $1.timestamp }).first {
                if calendar.isDateInToday(lastCompletion.timestamp) {
                    return calendar.date(byAdding: .day, value: 1, to: Date())
                }
            }
            return Date()
            
        case .specificDays:
            guard let days = habit.cadenceConfig.days else { return nil }
            var nextDate = Date()
            for i in 0..<7 {
                let checkDate = calendar.date(byAdding: .day, value: i, to: Date())!
                let weekday = calendar.component(.weekday, from: checkDate) - 1
                if days.contains(weekday) {
                    nextDate = checkDate
                    break
                }
            }
            return nextDate
            
        case .everyNDays:
            guard let interval = habit.cadenceConfig.intervalDays else { return nil }
            if let lastCompletion = completions.sorted(by: { $0.timestamp > $1.timestamp }).first {
                return calendar.date(byAdding: .day, value: interval, to: lastCompletion.timestamp)
            }
            return Date()
            
        case .specificDate:
            guard let dayOfMonth = habit.cadenceConfig.dayOfMonth else { return nil }
            let today = Date()
            let currentDay = calendar.component(.day, from: today)
            let currentMonth = calendar.component(.month, from: today)
            let currentYear = calendar.component(.year, from: today)
            
            if currentDay < dayOfMonth {
                return calendar.date(from: DateComponents(year: currentYear, month: currentMonth, day: dayOfMonth))
            } else {
                let nextMonth = currentMonth == 12 ? 1 : currentMonth + 1
                let nextYear = currentMonth == 12 ? currentYear + 1 : currentYear
                return calendar.date(from: DateComponents(year: nextYear, month: nextMonth, day: dayOfMonth))
            }
            
        case .everyNMonths:
            guard let interval = habit.cadenceConfig.intervalMonths else { return nil }
            if let lastCompletion = completions.sorted(by: { $0.timestamp > $1.timestamp }).first {
                return calendar.date(byAdding: .month, value: interval, to: lastCompletion.timestamp)
            }
            return Date()
            
        case .oneTime:
            // Next due date is the scheduled date; once that day passes (or the
            // habit is completed), there is no further due date.
            guard let scheduled = habit.cadenceScheduledDate else { return nil }
            let hasCompleted = completions.contains {
                calendar.isDate($0.timestamp, inSameDayAs: scheduled)
            }
            if hasCompleted { return nil }
            return scheduled
            
        default:
            return nil
        }
    }
    
    // MARK: - Helper Methods
    
    private func isInCurrentWeek(_ date: Date) -> Bool {
        return isInWeek(date, containing: Date())
    }
    
    private func isInCurrentMonth(_ date: Date) -> Bool {
        return isInMonth(date, containing: Date())
    }
    
    private func isInWeek(_ date: Date, containing referenceDate: Date) -> Bool {
        calendar.isDate(date, equalTo: referenceDate, toGranularity: .weekOfYear)
    }
    
    private func isInMonth(_ date: Date, containing referenceDate: Date) -> Bool {
        calendar.isDate(date, equalTo: referenceDate, toGranularity: .month)
    }
}
