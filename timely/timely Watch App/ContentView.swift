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
        ZStack {
            Color.black.ignoresSafeArea()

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
        // The whole screen is the button: she doesn't have to aim.
        .contentShape(Rectangle())
        .onTapGesture { flow.tap() }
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
                if let reminder = flow.displayedReminder(at: now) {
                    VStack(spacing: 2) {
                        clock
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .accessibilityHidden(true)
                        ReminderCardView(reminder: reminder, iconSize: 72)
                    }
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
        ReminderCardView(reminder: reminder, iconSize: 100)
            // Always On: dim everything so even fewer pixels draw power.
            .opacity(isLuminanceReduced ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(reminder.label) at \(reminder.timeText)"))
        .accessibilityHint(Text("Tap to hear it"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Icon + 2 words + time, shared by the alert and the watch face.
private struct ReminderCardView: View {
    let reminder: WatchReminder
    let iconSize: CGFloat

    var body: some View {
        // Size order: icon first, then the 2 words, then the time.
        VStack(spacing: 6) {
            ReminderIconView(reminder: reminder, size: iconSize)
            // The words may wrap to two lines rather than shrink below the time.
            Text(reminder.shortTitle)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.white)
            Text(reminder.timeText)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - B2 / B3 · Speaking

private struct SpeakingView: View {
    let reminder: WatchReminder
    /// 0 = title and time, 1 = details.
    let level: Int

    var body: some View {
        VStack(spacing: 6) {
            ReminderIconView(reminder: reminder, size: 90)
            Text(reminder.shortTitle)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.white)
            HStack(spacing: 6) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 16, weight: .bold))
                    .symbolEffect(.variableColor.iterative)
                Text("Speaking")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.white)

            // Two dots: which level she is hearing, only when there are details to come.
            if reminder.detailsSpeech != nil {
                HStack(spacing: 5) {
                    ForEach(0..<2, id: \.self) { index in
                        Circle()
                            .fill(index == level ? Color.white : Color.white.opacity(0.35))
                            .frame(width: 6, height: 6)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Speaking"))
        .accessibilityHint(Text(level == 0 && reminder.detailsSpeech != nil ? "Tap to hear the details" : "Tap to stop"))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Icon

/// Same look as on the iPhone: a black symbol on a colored circle, or a photo
/// with a colored ring. The black glyph lets those pixels stay off too.
struct ReminderIconView: View {
    let reminder: WatchReminder
    var size: CGFloat = 64

    var body: some View {
        let color = Color(hex: reminder.colorHex)
        Group {
            if reminder.imageFileName != nil {
                // Photos aren't sent to the watch yet; a person keeps the ring color.
                Circle()
                    .strokeBorder(color, lineWidth: max(3, size * 0.07))
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: size * 0.45, weight: .bold))
                            .foregroundStyle(color)
                    }
            } else if let symbol = reminder.symbolName {
                Circle()
                    .fill(color)
                    .overlay {
                        Image(systemName: symbol)
                            .font(.system(size: size * 0.5, weight: .bold))
                            .foregroundStyle(.black)
                    }
            } else {
                Circle()
                    .strokeBorder(.white, lineWidth: max(2, size * 0.05))
                    .overlay {
                        Image(systemName: "calendar")
                            .font(.system(size: size * 0.42, weight: .semibold))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: size, height: size)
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
