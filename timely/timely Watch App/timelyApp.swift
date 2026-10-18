//
//  timelyApp.swift
//  timely Watch App
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

@main
struct timely_Watch_AppApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // A test day around the launch time; the iPhone's events replace it when they arrive.
            ContentView(reminders: WatchReminder.mock)
            #else
            ContentView()
            #endif
        }
    }
}
