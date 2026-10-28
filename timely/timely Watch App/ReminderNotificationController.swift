//
//  ReminderNotificationController.swift
//  timely Watch App
//
//  The screen the notification shows when she raises her wrist: the same big
//  icon, 2 words and time as the app's alert, on pure black.
//

import SwiftUI
import UserNotifications
import WatchKit

final class ReminderNotificationController: WKUserNotificationHostingController<ReminderNotificationView> {
    private var reminder: WatchReminder?

    override var body: ReminderNotificationView {
        ReminderNotificationView(reminder: reminder)
    }

    /// Called before the system reads `body`, so the icon is ready when it draws.
    override func didReceive(_ notification: UNNotification) {
        reminder = ReminderNotifications.reminder(from: notification.request.content.userInfo)
    }
}

struct ReminderNotificationView: View {
    let reminder: WatchReminder?

    var body: some View {
        if let reminder {
            VStack(spacing: 6) {
                ReminderIconView(reminder: reminder, size: 150)
                Text(reminder.shortTitle)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.white)
                Text(reminder.timeText)
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(reminder.label) at \(reminder.timeText)"))
        }
    }
}

#Preview("Notification") {
    ReminderNotificationView(reminder: WatchReminder.mock[1])
}
