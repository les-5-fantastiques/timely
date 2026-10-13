//
//  OnboardingView.swift
//  timely
//
//  Very short first launch: what the app does, Calendar access,
//  and how to write a sentence that the watch reads aloud.
//

import SwiftUI

struct OnboardingView: View {
    let onFinish: () -> Void

    @Environment(TimelyStore.self) private var store
    @State private var step = Step.welcome

    private enum Step {
        case welcome
        case notes
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                switch step {
                case .welcome:
                    welcome
                case .notes:
                    notes
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .animation(.default, value: step)
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            EventIconView(source: .symbol(name: "soccerball", colorHex: Palette.green.hex), size: 96)
                .padding(.top, 40)

            Text("Timely shows her day on her watch, with big pictures and a voice.")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text("Timely reads the events from your Calendar.")
                .font(.body)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)

            Button {
                Task {
                    await store.requestCalendarAccess()
                    step = .notes
                }
            } label: {
                Label("Allow Calendar", systemImage: "calendar")
            }
            .buttonStyle(FilledButtonStyle())
        }
    }

    private var notes: some View {
        VStack(spacing: 24) {
            Text("Write a sentence for her")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .padding(.top, 40)

            Text("In the Calendar, write a sentence in the event's Notes. The watch reads it out loud.")
                .font(.body)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)

            // Example of a Calendar event.
            VStack(alignment: .leading, spacing: 10) {
                Text("Match vs Gatineau")
                    .font(.headline)
                Text("17:00")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                Divider()
                Text("Notes")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)
                Text("Everybody's wearing pink.")
                    .font(.body)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Palette.warning.opacity(0.35))
                    }
            }
            .card()
            .accessibilityElement(children: .combine)

            Button("Start", action: onFinish)
                .buttonStyle(FilledButtonStyle())
        }
    }
}

#Preview {
    OnboardingView {}
        .environment(TimelyStore.mock(calendarAccess: .notDetermined))
}
