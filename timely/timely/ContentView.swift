// xcode: set sdk=iOS

//
//  ContentView.swift
//  timely
//
//  Created by Compte invité on 2026-09-28.
//

import SwiftUI

struct ContentView: View {
    @AppStorage("hasFinishedOnboarding") private var hasFinishedOnboarding = false

    var body: some View {
        TabView {
            Tab("Today", systemImage: "calendar") {
                TodayView()
            }
            Tab("Icons", systemImage: "square.grid.3x3.fill") {
                IconsView()
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                SettingsView()
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { !hasFinishedOnboarding },
            set: { hasFinishedOnboarding = !$0 }
        )) {
            OnboardingView {
                hasFinishedOnboarding = true
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(TimelyStore.mock())
}
