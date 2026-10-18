//
//  Cards.swift
//  timely
//
//  Small building blocks shared by the screens.
//

import SwiftUI

/// White rounded card on the grouped gray background.
struct CardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            }
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardModifier(padding: padding))
    }
}

/// Big filled button (blue by default, black for "Play an example").
struct FilledButtonStyle: ButtonStyle {
    var color: Color = Palette.actionFill

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color)
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Outlined blue button ("Add an icon").
struct OutlinedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.action)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Palette.action, lineWidth: 1.5)
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Black "ON THE WATCH" preview card shown on the event detail screen.
struct WatchPreviewCard: View {
    let source: IconSource?
    let label: String

    var body: some View {
        HStack(spacing: 14) {
            EventIconView(source: source, size: 52)
                .environment(\.colorScheme, .dark)
            VStack(alignment: .leading, spacing: 2) {
                Text("ON THE WATCH")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Text(label)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.black)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("On the watch: \(label), \(source.accessibilityDescription)"))
    }
}
