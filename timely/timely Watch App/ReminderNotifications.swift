//
//  ReminderNotifications.swift
//  timely Watch App
//
//  Schedules each reminder as a real watch notification, so it pops up
//  (vibration + icon) even when the app is closed. Tapping it opens the app
//  on the same alert screen, ready for the two taps that read it out loud.
//

import Foundation
import UserNotifications
import WatchKit

final class ReminderNotifications: NSObject {
    static let shared = ReminderNotifications()

    /// Links the notifications to `ReminderNotificationController`'s big-icon screen.
    static let categoryIdentifier = "timely.reminder"
    /// The reminder's JSON, so the notification screen can draw its icon.
    nonisolated static let reminderKey = "reminder"

    private let center = UNUserNotificationCenter.current()
    private weak var flow: ReminderFlow?
    /// A notification tapped before the app's screen was ready.
    private var pendingReminder: WatchReminder?
    /// The last reminders asked for, so they can be scheduled again once she allows notifications.
    private var lastRequest: (reminders: [WatchReminder], leadTimeMinutes: Int)?

    /// Call at launch, before the system hands over a tapped notification.
    func activate() {
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.categoryIdentifier, actions: [], intentIdentifiers: [])
        ])
        Task { @MainActor in
            // Requests added before the answer can be lost, so schedule again once allowed.
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            if granted, let lastRequest {
                schedule(reminders: lastRequest.reminders, leadTimeMinutes: lastRequest.leadTimeMinutes)
            }
        }
    }

    /// Connects the app's screen; shows a notification she tapped to open the app.
    func attach(_ flow: ReminderFlow) {
        guard self.flow !== flow else { return }
        self.flow = flow
        schedule(reminders: flow.reminders, leadTimeMinutes: flow.leadTimeMinutes)
        if let pendingReminder {
            flow.present(pendingReminder)
            self.pendingReminder = nil
        }
    }

    /// Replaces the scheduled notifications with one per upcoming reminder,
    /// `leadTimeMinutes` before its start.
    func schedule(reminders: [WatchReminder], leadTimeMinutes: Int) {
        lastRequest = (reminders, leadTimeMinutes)
        center.removeAllPendingNotificationRequests()
        let now = Date.now
        let encoder = JSONEncoder()

        let upcoming = reminders
            .map { ($0, $0.start.addingTimeInterval(-Double(leadTimeMinutes) * 60)) }
            .filter { $0.1 > now }
            // The system keeps at most 64 pending notifications per app.
            .prefix(60)

        for (reminder, remindAt) in upcoming {
            let content = UNMutableNotificationContent()
            content.title = reminder.shortTitle
            content.body = reminder.timeText
            content.sound = .default
            content.categoryIdentifier = Self.categoryIdentifier
            if let data = try? encoder.encode(reminder) {
                content.userInfo = [Self.reminderKey: data]
            }

            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second], from: remindAt
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: "reminder-\(reminder.id)", content: content, trigger: trigger)
            center.add(request)
        }
    }

    static func reminder(from userInfo: [AnyHashable: Any]) -> WatchReminder? {
        reminder(from: userInfo[reminderKey] as? Data)
    }

    static func reminder(from data: Data?) -> WatchReminder? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(WatchReminder.self, from: data)
    }

    // MARK: Delivery

    /// The app is open: it shows its own alert. Otherwise the system banner pops up.
    fileprivate func willPresent(_ reminder: WatchReminder?) -> UNNotificationPresentationOptions {
        let isActive = WKApplication.shared().applicationState == .active
        if let reminder, let flow {
            flow.presentIfNew(reminder)
            if isActive { return [] }
        }
        return [.banner, .sound]
    }

    /// She tapped the notification: open on its alert screen.
    fileprivate func didOpen(_ reminder: WatchReminder) {
        if let flow {
            flow.present(reminder)
        } else {
            pendingReminder = reminder
        }
    }
}

// The completion-handler versions, not the `async` ones: the system must be
// called back on the main thread, and an `async` delegate method calls it back
// from a background thread, which makes watchOS abort the app when she taps
// the notification.
extension ReminderNotifications: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let data = notification.request.content.userInfo[Self.reminderKey] as? Data
        nonisolated(unsafe) let completionHandler = completionHandler
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                completionHandler(self.willPresent(Self.reminder(from: data)))
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let isOpened = response.actionIdentifier == UNNotificationDefaultActionIdentifier
        let data = response.notification.request.content.userInfo[Self.reminderKey] as? Data
        nonisolated(unsafe) let completionHandler = completionHandler
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if isOpened, let reminder = Self.reminder(from: data) {
                    self.didOpen(reminder)
                }
                completionHandler()
            }
        }
    }
}
