import Foundation
import UserNotifications

class NotificationService: ObservableObject {
    static let shared = NotificationService()
    
    @Published var isAuthorized: Bool = false
    
    private let center = UNUserNotificationCenter.current()
    
    // MARK: - Authorization
    
    func requestAuthorization() async {
        do {
            let options: UNAuthorizationOptions = [.alert, .sound, .badge]
            isAuthorized = try await center.requestAuthorization(options: options)
        } catch {
            print("Notification authorization error: \(error)")
        }
    }
    
    // MARK: - Schedule Habit Notification
    
    func scheduleHabitNotification(habit: Habit, at time: Date = Date()) async throws {
        guard isAuthorized else { return }
        
        // Remove existing notifications for this habit
        center.removePendingNotificationRequests(withIdentifiers: [habit.id.uuidString])
        
        // Create content
        let content = UNMutableNotificationContent()
        content.title = "\(habit.emoji ?? "🎯") Time for \(habit.name)"
        content.body = notificationBody(for: habit)
        content.sound = .default
        content.badge = 1
        
        // Create trigger (daily at specified time)
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)
        
        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        
        // Create request
        let request = UNNotificationRequest(
            identifier: habit.id.uuidString,
            content: content,
            trigger: trigger
        )
        
        try await center.add(request)
    }
    
    // MARK: - Cancel Habit Notification
    
    func cancelHabitNotification(habit: Habit) {
        center.removePendingNotificationRequests(withIdentifiers: [habit.id.uuidString])
    }
    
    // MARK: - Schedule Streak at Risk Notification
    
    func scheduleStreakAtRiskNotification(habit: Habit) async throws {
        guard isAuthorized else { return }
        
        let content = UNMutableNotificationContent()
        content.title = "🔥 Streak at risk!"
        content.body = "Complete \(habit.name) today to keep your streak going!"
        content.sound = .default
        
        // Trigger in 2 hours if not completed
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 7200, repeats: false)
        
        let request = UNNotificationRequest(
            identifier: "\(habit.id.uuidString)-streak-risk",
            content: content,
            trigger: trigger
        )
        
        try await center.add(request)
    }
    
    // MARK: - Celebration Notification
    
    func scheduleMilestoneNotification(habit: Habit, streak: Int) async throws {
        guard isAuthorized else { return }
        
        let content = UNMutableNotificationContent()
        content.title = milestoneTitle(for: streak)
        content.body = "You've reached a \(streak)-day streak for \(habit.name)!"
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: "\(habit.id.uuidString)-milestone-\(streak)",
            content: content,
            trigger: nil
        )
        
        try await center.add(request)
    }
    
    // MARK: - Helpers
    
    private func notificationBody(for habit: Habit) -> String {
        switch habit.cadenceType {
        case .daily:
            return "Keep your streak going!"
        case .multiplePerDay:
            return "Time for another round!"
        case .specificDays:
            return "Today's the day!"
        case .timesPerWeek:
            return "One step closer to your weekly goal."
        case .timesPerMonth:
            return "Make progress on your monthly goal."
        case .specificDate:
            return "Your monthly habit is due today."
        case .everyNDays:
            return "It's time for this habit again."
        case .everyNMonths:
            return "Your monthly habit is due again."
        }
    }
    
    private func milestoneTitle(for streak: Int) -> String {
        switch streak {
        case 7:
            return "🎉 1 Week Strong!"
        case 14:
            return "⭐️ 2 Weeks!"
        case 30:
            return "🏆 1 Month!"
        case 100:
            return "💎 100 Days!"
        default:
            return "🔥 \(streak) Days!"
        }
    }
    
    // MARK: - Check Pending Notifications
    
    func pendingNotifications() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }
}
