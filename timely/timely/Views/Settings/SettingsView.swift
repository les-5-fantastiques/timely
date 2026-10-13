//
//  SettingsView.swift
//  timely
//

import SwiftUI

struct SettingsView: View {
    @Environment(TimelyStore.self) private var store
    @State private var speech = SpeechPreview()

    private let leadTimes = [5, 10, 15, 30]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    voiceSection
                    reminderSection
                    watchSection
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .background { Color(.systemGroupedBackground).ignoresSafeArea() }
            .navigationTitle("Settings")
        }
    }

    // MARK: Voice

    @ViewBuilder
    private var voiceSection: some View {
        SectionTitle("Voice")
        Text("When should the watch speak?")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)

        VoiceModeOption(
            title: "Off",
            detail: "Only vibration + big icon.",
            isSelected: store.voiceMode == .off
        ) { store.setVoiceMode(.off) }

        VoiceModeOption(
            title: "On tap",
            detail: "Speaks when she taps the watch. Recommended.",
            isSelected: store.voiceMode == .onTap
        ) { store.setVoiceMode(.onTap) }

        VoiceModeOption(
            title: "Automatic",
            detail: "Speaks every reminder out loud.",
            isSelected: store.voiceMode == .automatic
        ) { store.setVoiceMode(.automatic) }

        if store.voiceMode != .off {
            VStack(alignment: .leading, spacing: 10) {
                Text("Voice speed")
                    .font(.headline)
                Picker("Voice speed", selection: Binding(
                    get: { store.voiceSpeed },
                    set: { store.setVoiceSpeed($0) }
                )) {
                    Text("Slow").tag(VoiceSpeed.slow)
                    Text("Medium").tag(VoiceSpeed.moderate)
                    Text("Normal").tag(VoiceSpeed.normal)
                }
                .pickerStyle(.segmented)
            }
            .card()
        }

        Button {
            speech.play(String(localized: "Soccer game at 5 PM. Everybody's wearing pink."), speed: store.voiceSpeed)
        } label: {
            Label("Play an example", systemImage: "play.fill")
        }
        .buttonStyle(FilledButtonStyle(color: .black))

        if !speech.hasNaturalVoice {
            Label {
                Text("For a more natural voice, download an Enhanced or Premium voice in Settings > Accessibility > Spoken Content > Voices.")
            } icon: {
                Image(systemName: "waveform")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }

        Toggle(isOn: Binding(
            get: { store.vibrationEnabled },
            set: { store.setVibrationEnabled($0) }
        )) {
            Label("Vibration", systemImage: "iphone.radiowaves.left.and.right")
                .font(.headline)
        }
        .tint(Palette.green.color)
        .card()
    }

    // MARK: Reminder

    @ViewBuilder
    private var reminderSection: some View {
        SectionTitle("Reminders")
            .padding(.top, 12)

        VStack(alignment: .leading, spacing: 10) {
            Text("Remind her before an event")
                .font(.headline)
            Picker("Remind her before an event", selection: Binding(
                get: { store.leadTimeMinutes },
                set: { store.setLeadTime(minutes: $0) }
            )) {
                ForEach(leadTimes, id: \.self) { minutes in
                    Text("\(minutes) min").tag(minutes)
                }
            }
            .pickerStyle(.segmented)
        }
        .card()
    }

    // MARK: Watch

    @ViewBuilder
    private var watchSection: some View {
        SectionTitle("Watch")
            .padding(.top, 12)

        VStack(alignment: .leading, spacing: 12) {
            Button {
                Task { await store.syncNow() }
            } label: {
                if store.isSyncing {
                    ProgressView().tint(.white)
                } else {
                    Label("Sync watch now", systemImage: "arrow.triangle.2.circlepath")
                }
            }
            .buttonStyle(FilledButtonStyle())
            .disabled(store.isSyncing)

            Group {
                if let lastSync = store.lastSync {
                    Text("Last sync: \(lastSync.formatted(date: .omitted, time: .shortened))")
                } else {
                    Text("Not synced yet")
                }
            }
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .frame(maxWidth: .infinity)
        }
        .card()
    }
}

private struct SectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)
    }
}

/// Radio card from the Figma design (Off / On tap / Automatic).
private struct VoiceModeOption: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Palette.action : .secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? Palette.action.opacity(0.1) : Color(.secondarySystemGroupedBackground))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Palette.action : .clear, lineWidth: 2)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    SettingsView()
        .environment(TimelyStore.mock())
}
