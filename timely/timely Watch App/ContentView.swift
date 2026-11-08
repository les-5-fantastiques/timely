//
//  ContentView.swift
//  timely Watch App
//
//  Created by Compte invité on 2026-09-28.
//
//  Everything is drawn on pure black: on the OLED screen black pixels are
//  turned off, so only the icon, the words and the time use battery.
//

import SwiftUI

struct ContentView: View {
    @State private var flow: ReminderFlow
    /// Kept alive for the whole app: it receives the events from the iPhone.
    @State private var phoneSync: PhoneSync

    /// Starts empty: the events come from the iPhone (previews pass mock ones).
    init(reminders: [WatchReminder] = []) {
        let flow = ReminderFlow(reminders: reminders)
        _flow = State(initialValue: flow)
        _phoneSync = State(initialValue: PhoneSync(flow: flow))
    }

    var body: some View {
        // The stack owns the bar that holds the system clock, so it can be hidden.
        NavigationStack {
            screen
        }
    }

    private var screen: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Group {
                switch flow.step {
                case .idle:
                    WatchFaceView(flow: flow)
                case .alert(let reminder):
                    AlertView(reminder: reminder)
                case .speakingTitle(let reminder):
                    SpeakingView(reminder: reminder, level: 0)
                case .speakingDetails(let reminder):
                    SpeakingView(reminder: reminder, level: 1)
                }
            }
            // The system clock is hidden, so the icon can use the top of the screen too.
            .ignoresSafeArea(edges: .vertical)
        }
        // No system clock at the top: the event's time is already under the icon.
        .toolbarVisibility(.hidden, for: .navigationBar)
        // The whole screen is the button: she doesn't have to aim.
        .contentShape(Rectangle())
        .onTapGesture { flow.tap() }
        // Here rather than in `init`, which SwiftUI may call again with a throwaway flow.
        .onAppear { ReminderNotifications.shared.attach(flow) }
        .containerBackground(.black, for: .navigation)
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.2), value: flow.step)
    }
}

// MARK: - A0 / B0 · Watch face

private struct WatchFaceView: View {
    let flow: ReminderFlow

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = context.date
            let clock = Text(now.formatted(date: .omitted, time: .shortened))
                .monospacedDigit()
                .foregroundStyle(.white)

            Group {
                // The event happening now; the next one only when nothing is happening
                // or when its reminder time has come. Once the day is over, only the time.
                // No clock above the icon: the event's time is already under it,
                // so all the room goes to the icon.
                if let reminder = flow.displayedReminder(at: now) {
                    ReminderCardView(reminder: reminder)
                    .opacity(isLuminanceReduced ? 0.5 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(reminder.label) at \(reminder.timeText)"))
                    .accessibilityHint(Text("Tap to hear it"))
                    .accessibilityAddTraits(.isButton)
                } else {
                    clock
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onChange(of: now, initial: true) { _, date in
                flow.checkForDueReminder(at: date)
            }
            // Until the iPhone sends real reminders, a long press shows the next one
            // (or the last one of the day, so it can be tried at any hour).
            .onLongPressGesture {
                if let reminder = flow.nextReminder(after: now) ?? flow.reminders.last {
                    flow.present(reminder)
                }
            }
        }
    }
}

// MARK: - B1 · Vibrates + icon

private struct AlertView: View {
    let reminder: WatchReminder

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        ReminderCardView(reminder: reminder)
            // Always On: dim everything so even fewer pixels draw power.
            .opacity(isLuminanceReduced ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(reminder.label) at \(reminder.timeText)"))
        .accessibilityHint(Text("Tap to hear it"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Icon on top, then the 2 words one per line, then the time. Shared by the
/// watch face, the alert and the speaking screens.
///
/// Every size is a share of the screen height, so the same layout fits from the
/// smallest watch (about 197 pt tall) to the largest (about 257 pt):
/// icon 55%, each word line about 14%, the time about 9%, plus small margins.
private struct ReminderCardView: View {
    let reminder: WatchReminder

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            VStack(spacing: 0) {
                ReminderIconView(reminder: reminder, size: height * 0.55)
                    // Clear of the system clock in the top corner.
                    .padding(.top, height * 0.04)

                Spacer(minLength: 0)

                // Size order: icon first, then the words, then the time.
                ForEach(Array(reminder.titleWords.enumerated()), id: \.offset) { _, word in
                    Text(word)
                        .font(.system(size: height * 0.115, weight: .heavy, design: .rounded))
                        // A long word shrinks instead of being cut.
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(.white)
                }
                Text(reminder.timeText)
                    .font(.system(size: height * 0.075, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 8)
            .padding(.bottom, height * 0.02)
        }
    }
}

// MARK: - B2 / B3 · Speaking

private struct SpeakingView: View {
    let reminder: WatchReminder
    /// 0 = title and time, 1 = details.
    let level: Int

    var body: some View {
        // Same screen as the alert; only a flashing speaker in the corner says it's speaking.
        ReminderCardView(reminder: reminder)
            .overlay(alignment: .topLeading) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .symbolEffect(.pulse, options: .repeating)
                    // Away from the screen's rounded corner.
                    .padding(.top, 14)
                    .padding(.leading, 14)
            }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Speaking"))
        .accessibilityHint(Text(speakingHint))
        .accessibilityAddTraits(.isButton)
    }

    /// Matches what the next tap does (see `ReminderFlow.tap`).
    private var speakingHint: String {
        if reminder.detailsSpeech == nil { return String(localized: "Tap to hear it again") }
        return level == 0 ? String(localized: "Tap to hear the details") : String(localized: "Tap to stop")
    }
}

// MARK: - Icon

/// Same look as on the iPhone: a black symbol on a colored circle, or a photo
/// with a colored ring. The black glyph lets those pixels stay off too.
///
/// `size` is the largest the icon may be: it takes whatever room the words and
/// the time leave, so it stays as big as possible on every watch size.
struct ReminderIconView: View {
    let reminder: WatchReminder
    var size: CGFloat = 64

    var body: some View {
        let color = Color(hex: reminder.colorHex)
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            Group {
                if reminder.imageFileName != nil {
                    // Photos aren't sent to the watch yet; a person keeps the ring color.
                    Circle()
                        .strokeBorder(color, lineWidth: max(3, side * 0.07))
                        .overlay {
                            Image(systemName: "person.fill")
                                .font(.system(size: side * 0.45, weight: .bold))
                                .foregroundStyle(color)
                        }
                } else if let symbol = reminder.symbolName {
                    Circle()
                        .fill(color)
                        .overlay {
                            Image(systemName: symbol)
                                .font(.system(size: side * 0.5, weight: .bold))
                                .foregroundStyle(.black)
                        }
                } else {
                    Circle()
                        .strokeBorder(.white, lineWidth: max(2, side * 0.05))
                        .overlay {
                            Image(systemName: "calendar")
                                .font(.system(size: side * 0.42, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: size, maxHeight: size)
        .accessibilityHidden(true)
    }
}

#Preview("Watch face") {
    ContentView(reminders: WatchReminder.mock)
}

#Preview("Alert") {
    ZStack {
        Color.black.ignoresSafeArea()
        AlertView(reminder: WatchReminder.mock[1])
    }
}

#Preview("Speaking") {
    ZStack {
        Color.black.ignoresSafeArea()
        SpeakingView(reminder: WatchReminder.mock[1], level: 0)
    }
}
