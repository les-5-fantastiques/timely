//
//  timelyApp.swift
//  timely
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

@main
struct timelyApp: App {
    // Reads the real Calendar. Previews keep using TimelyStore.mock().
    @State private var store = TimelyStore.live()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                #if DEBUG
                // Launching with `-addTestEvents YES` adds the test events, like the
                // Settings → Testing button (for testing without tapping the phone).
                // `-resetTestEvents YES` first removes the earlier ones.
                .task {
                    let defaults = UserDefaults.standard
                    if defaults.bool(forKey: "resetTestEvents") {
                        try? store.removeTestEvents()
                    }
                    if defaults.bool(forKey: "addTestEvents") {
                        try? store.addTestEvents()
                    }
                }
                #endif
        }
    }
}
