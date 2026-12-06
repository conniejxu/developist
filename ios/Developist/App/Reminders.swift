import Foundation
import UserNotifications

/// Gentle reminders on the client's phone: when something needs them, a nudge after 2 days and again after 5,
/// plus a reminder an hour before each call. Rebuilt every time the project loads, so done items stop reminding.
@MainActor
enum Reminders {
    private static let prefix = "developist.reminder."

    static func schedule(for store: ProjectStore) {
        let center = UNUserNotificationCenter.current()
        let pid = store.project.id.uuidString.lowercased()
        let needs = store.needsClient
        let meetings = store.meetings.filter(\.isUpcoming)
        let business = store.project.business
        Task {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized else { return }
            let pending = await center.pendingNotificationRequests()
            let mine = pending.map(\.identifier).filter { $0.hasPrefix(prefix + pid) }
            center.removePendingNotificationRequests(withIdentifiers: mine)

            if let first = needs.first {
                let more = needs.count > 1 ? " and \(needs.count - 1) more" : ""
                for (i, days) in [2, 5].enumerated() {
                    let content = UNMutableNotificationContent()
                    content.title = i == 0 ? "\(business) is waiting on you" : "Still waiting: \(business)"
                    content.body = "\(first.title)\(more). It only takes a minute."
                    content.sound = .default
                    content.userInfo = ["project": pid]
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: morning(inDays: days).timeIntervalSinceNow, repeats: false)
                    try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(pid).needs.\(days)", content: content, trigger: trigger))
                }
            }
            for m in meetings {
                let fire = m.startsAt.addingTimeInterval(-3600)
                guard fire > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = "Call with The Developist in an hour"
                content.body = "\(m.placeLabel) at \(m.startsAt.formatted(date: .omitted, time: .shortened))\(m.topic.map { ": \($0)" } ?? "")"
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSinceNow, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(pid).call.\(m.id.uuidString)", content: content, trigger: trigger))
            }
        }
    }

    /// The studio's own reminders: an hour before each call.
    static func scheduleStudio(meetings: [Meeting]) {
        let center = UNUserNotificationCenter.current()
        Task {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized else { return }
            let pending = await center.pendingNotificationRequests()
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix + "studio") })
            for m in meetings where m.isUpcoming {
                let fire = m.startsAt.addingTimeInterval(-3600)
                guard fire > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = "Call with \(m.clientName ?? m.clientEmail) in an hour"
                content.body = "\(m.placeLabel)\(m.topic.map { ": \($0)" } ?? "")\(m.recordOk ? ". They're OK with recording." : "")"
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSinceNow, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "\(prefix)studio.\(m.id.uuidString)", content: content, trigger: trigger))
            }
        }
    }

    /// The studio's follow-up nudge for a request: 9 AM on the chosen day. Passing nil clears it.
    static func followUp(_ request: AppRequest, on day: Date?) {
        let center = UNUserNotificationCenter.current()
        let id = "\(prefix)studio.follow.\(request.id.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let day else { return }
        let cal = Calendar.current
        let fire = cal.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
        guard fire > Date() else { return }
        Task {
            var settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                settings = await center.notificationSettings()
            }
            guard settings.authorizationStatus == .authorized else { return }
            let content = UNMutableNotificationContent()
            content.title = "Follow up with \(request.title)"
            content.body = "\(RequestStatus(rawValue: request.status)?.label ?? "Open") since \(request.createdAt.map(Fmt.day) ?? "recently"). A short note keeps it warm."
            content.sound = .default
            content.userInfo = ["request": request.id.uuidString.lowercased()]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, fire.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    /// 10 AM local time, n days from now.
    private static func morning(inDays n: Int) -> Date {
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: n, to: cal.startOfDay(for: Date())) ?? Date()
        return cal.date(bySettingHour: 10, minute: 0, second: 0, of: day) ?? day
    }
}
