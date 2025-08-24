import Foundation
import UserNotifications

enum NotificationManager {
    static func requestAuthorizationIfNeeded(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .notDetermined:
                var opts: UNAuthorizationOptions = [.alert, .sound, .badge]
                if #available(iOS 15.0, *) { opts.insert(.timeSensitive) }
                UNUserNotificationCenter.current().requestAuthorization(options: opts) { ok, _ in
                    completion?(ok)
                }
            case .denied:
                completion?(false)
            case .authorized, .provisional, .ephemeral:
                completion?(true)
            @unknown default:
                completion?(false)
            }
        }
    }

    @discardableResult
    static func schedule(title: String,
                         body: String?,
                         date: Date,
                         id: String = UUID().uuidString,
                         timeSensitive: Bool = true) -> String {
        let content = UNMutableNotificationContent()
        content.title = title
        if let body { content.body = body }
        content.sound = .default
        content.threadIdentifier = "events"
        if #available(iOS 15.0, *), timeSensitive {
            content.interruptionLevel = .timeSensitive
        }
        let comps = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute,.second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        return id
    }

    static func cancel(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

