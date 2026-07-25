import Foundation
import UserNotifications

enum NotificationManagerError: Error {
    case notAuthorized
}

@MainActor
class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    private static let uiTestDisableNotificationsArg = "UITEST_DISABLE_NOTIFICATIONS"
    
    private init() {
        requestAuthorization()
    }
    
    private var isDisabledForUITests: Bool {
        let processInfo = ProcessInfo.processInfo
        return processInfo.arguments.contains(Self.uiTestDisableNotificationsArg)
            || processInfo.environment[Self.uiTestDisableNotificationsArg] == "1"
    }
    
    func requestAuthorization() {
        guard !isDisabledForUITests else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }
    
    func scheduleStreakReminder(hour: Int, minute: Int) {
        guard !isDisabledForUITests else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["streak_reminder"])
        
        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let content = UNMutableNotificationContent()
        content.title = "Keep your streak alive!"
        content.body = "Jump into MathPath and practice a few minutes today."
        content.sound = .default
        
        let request = UNNotificationRequest(identifier: "streak_reminder", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
    
    func cancelStreakReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["streak_reminder"])
    }
}
