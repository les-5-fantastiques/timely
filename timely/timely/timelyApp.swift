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
        }
    }
}
