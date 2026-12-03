//
//  SettingsView.swift
//  timely
//

import AVFoundation
import SwiftUI

struct SettingsView: View {
    @Environment(TimelyStore.self) private var store
    @State private var speech = SpeechPreview()
    @State private var testEventsMessage: String?

    private let leadTimes = [5, 10, 15, 30]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    voiceSection
                    reminderSection
                    watchSection
                    teacherSection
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

            voicePicker
            personalVoiceCard
        }

        Button {
            speech.play(
                String(localized: "Soccer game at 5 PM. Everybody's wearing pink."),
                speed: store.voiceSpeed,
                voiceIdentifier: store.voiceIdentifier
            )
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

        Label {
            Text("The watch uses the same speed and voice. If the watch doesn't have that voice, it uses its most natural one: download a Premium voice on the watch too, in its Settings > Accessibility > Spoken Content.")
        } icon: {
            Image(systemName: "applewatch")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)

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

    private var voicePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Whose voice")
                .font(.headline)
            Picker("Whose voice", selection: Binding(
                get: { store.voiceIdentifier },
                set: { store.setVoice(identifier: $0) }
            )) {
                Text("Most natural").tag(String?.none)
                if !speech.personalVoices.isEmpty {
                    Section("My voice") {
                        ForEach(speech.personalVoices, id: \.identifier) { voice in
                            Text(voice.name).tag(Optional(voice.identifier))
                        }
                    }
                }
                Section("Voices") {
                    ForEach(speech.voices, id: \.identifier) { voice in
                        Text(voice.displayName).tag(Optional(voice.identifier))
                    }
                }
            }
            .pickerStyle(.menu)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    /// Personal Voice: the parents record themselves once in iOS Settings,
    /// then the reminders are read in their own voice.
    @ViewBuilder
    private var personalVoiceCard: some View {
        switch speech.personalVoiceStatus {
        case .notDetermined:
            VStack(alignment: .leading, spacing: 10) {
                Label("Use your own voice", systemImage: "person.wave.2")
                    .font(.headline)
                Text("Reminders can be read in your voice. Record it once in Settings > Accessibility > Personal Voice, then allow Timely to use it.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                Button("Allow my Personal Voice") {
                    Task { await speech.requestPersonalVoiceAccess() }
                }
                .buttonStyle(FilledButtonStyle())
            }
            .card()
        case .authorized where speech.personalVoices.isEmpty:
            personalVoiceHint("No Personal Voice yet. Create one in Settings > Accessibility > Personal Voice and it will appear in the list above.")
        case .denied:
            personalVoiceHint("To use your own voice, turn on Timely in Settings > Accessibility > Personal Voice.")
        default:
            EmptyView()
        }
    }

    private func personalVoiceHint(_ text: LocalizedStringKey) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "person.wave.2")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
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

        Text("Tap and hold on the watch")
            .font(.headline)
            .padding(.top, 4)
        Text("A tap reads the event, the next tap the details, the next one goes back to the icon. Tap and hold works on the details.")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)

        VoiceModeOption(
            title: "While holding",
            detail: "Repeats the details while her finger stays on the watch, stops when she lets go.",
            isSelected: store.holdMode == .whileHolding
        ) { store.setHoldMode(.whileHolding) }

        VoiceModeOption(
            title: "Read to the end",
            detail: "Reads the details once, to the end, even after she lets go.",
            isSelected: store.holdMode == .readAll
        ) { store.setHoldMode(.readAll) }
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

            if let problem = store.watchSyncProblem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            }
        }
        .card()

        #if DEBUG
        testingCard
        #endif
    }

    // MARK: Teachers

    @ViewBuilder
    private var teacherSection: some View {
        SectionTitle("For teachers")
            .padding(.top, 12)

        VStack(alignment: .leading, spacing: 10) {
            Text("Send an event to a child's parents as a link. They accept it on their iPhone and it's added to their Calendar and the watch.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
            NavigationLink {
                SendInviteView()
            } label: {
                Label("Send an event to parents", systemImage: "paperplane.fill")
            }
            .buttonStyle(FilledButtonStyle())
        }
        .card()
    }

    #if DEBUG
    /// Only in test builds: fills today's Calendar so the watch reminders can be tried right away.
    private var testingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Testing", systemImage: "hammer")
                .font(.headline)
            Text("Adds 5 events to your Calendar, \(TimelyStore.testEventMinutes) min each, back to back, starting in 10 minutes. Adding them again replaces the last set. The watch reminds her \(store.leadTimeMinutes) min before each one.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
            Button {
                do {
                    try store.addTestEvents()
                    testEventsMessage = String(localized: "Added. They're on the Today tab and on the watch.")
                } catch {
                    testEventsMessage = error.localizedDescription
                }
            } label: {
                Label("Add test events", systemImage: "calendar.badge.plus")
            }
            .buttonStyle(FilledButtonStyle(color: .black))
            .disabled(store.calendarAccess != .granted)

            if let testEventsMessage {
                Text(testEventsMessage)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
            }
        }
        .card()
    }
    #endif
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
