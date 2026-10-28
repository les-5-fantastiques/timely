//
//  timelyApp.swift
//  timely Watch App
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

@main
struct timely_Watch_AppApp: App {
    init() {
        // Early, so a notification tapped while the app was closed reaches it.
        ReminderNotifications.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // A test day around the launch time; the iPhone's events replace it when they arrive.
            ContentView(reminders: WatchReminder.mock)
            #else
            ContentView()
            #endif
        }

        // The big-icon screen of the reminder notification.
        WKNotificationScene(
            controller: ReminderNotificationController.self,
            category: ReminderNotifications.categoryIdentifier
        )
    }
}
