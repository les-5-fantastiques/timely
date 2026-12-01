//
//  timelyApp.swift
//  timely Watch App
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

@main
struct timely_Watch_AppApp: App {
    private let flow: ReminderFlow
    /// Kept alive for the whole app: it receives the events and photos from the iPhone.
    private let phoneSync: PhoneSync

    init() {
        // Early, so a notification tapped while the app was closed reaches it.
        ReminderNotifications.shared.activate()
        #if DEBUG && targetEnvironment(simulator)
        // A test day around the launch time; the iPhone's events replace it when they arrive.
        // Simulator only: on a real watch it would look like real events until the first sync.
        let flow = ReminderFlow(reminders: WatchReminder.mock)
        #else
        let flow = ReminderFlow(reminders: [])
        #endif
        self.flow = flow
        // Here, not in a view: watchOS also starts the app without any screen to
        // deliver the iPhone's events, and they must still be received and scheduled.
        phoneSync = PhoneSync(flow: flow)
        ReminderNotifications.shared.attach(flow)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(flow: flow)
        }
        // watchOS wakes the app in the background when the iPhone sends new events.
        .backgroundTask(.watchConnectivity) {
            await PhoneSync.waitForPendingContent()
        }

        // The big-icon screen of the reminder notification.
        WKNotificationScene(
            controller: ReminderNotificationController.self,
            category: ReminderNotifications.categoryIdentifier
        )
    }
}
