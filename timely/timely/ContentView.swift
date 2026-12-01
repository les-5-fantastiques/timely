//
//  ContentView.swift
//  timely
//

import SwiftUI

struct ContentView: View {
    @AppStorage("hasFinishedOnboarding") private var hasFinishedOnboarding = false
    /// A teacher's event the parents just opened from a link, waiting for them to accept it.
    @State private var pendingInvite: TeacherInvite?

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
        .sheet(item: invite(shownDuringOnboarding: false)) { invite in
            InviteRequestView(invite: invite)
        }
        .fullScreenCover(isPresented: Binding(
            get: { !hasFinishedOnboarding },
            set: { hasFinishedOnboarding = !$0 }
        )) {
            OnboardingView {
                hasFinishedOnboarding = true
            }
            .sheet(item: invite(shownDuringOnboarding: true)) { invite in
                InviteRequestView(invite: invite)
            }
        }
        .onOpenURL { url in
            if let invite = TeacherInvite(url: url) {
                pendingInvite = invite
            }
        }
    }

    /// The invite sheet comes from whichever screen is on top: on first launch
    /// the onboarding covers the tabs, and only the top screen can show a sheet.
    private func invite(shownDuringOnboarding: Bool) -> Binding<TeacherInvite?> {
        Binding(
            get: { hasFinishedOnboarding != shownDuringOnboarding ? pendingInvite : nil },
            set: { pendingInvite = $0 }
        )
    }
}

#Preview {
    ContentView()
        .environment(TimelyStore.mock())
}
