//
//  EventIconView.swift
//  timely
//

import SwiftUI
import UIKit

/// Draws an event icon exactly as the watch shows it:
/// a symbol on a colored circle, a photo with a colored ring,
/// or an outlined calendar when there is no icon yet.
struct EventIconView: View {
    let source: IconSource?
    var size: CGFloat = 48

    @Environment(TimelyStore.self) private var store

    var body: some View {
        Group {
            switch source {
            case .symbol(let name, let colorHex):
                Circle()
                    .fill(Color(hex: colorHex))
                    .overlay {
                        Image(systemName: name)
                            .font(.system(size: size * 0.45, weight: .bold))
                            .foregroundStyle(.black)
                    }
            case .photo(let fileName, let colorHex):
                photo(fileName: fileName)
                    .clipShape(Circle())
                    .overlay {
                        Circle().strokeBorder(Color(hex: colorHex), lineWidth: max(3, size * 0.07))
                    }
            case nil:
                Circle()
                    .strokeBorder(.primary, lineWidth: max(2, size * 0.05))
                    .overlay {
                        Image(systemName: "calendar")
                            .font(.system(size: size * 0.42, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func photo(fileName: String) -> some View {
        if let image = UIImage(contentsOfFile: store.imageURL(for: fileName).path(percentEncoded: false)) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Color(.secondarySystemFill)
                .overlay {
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.45))
                        .foregroundStyle(.secondary)
                }
        }
    }
}

extension IconSource? {
    /// Spoken description used in VoiceOver labels.
    var accessibilityDescription: String {
        switch self {
        case .symbol(let name, let colorHex):
            let iconName = IconCatalog.name(forSymbol: name)
            let colorName = Palette.name(forHex: colorHex)
            return String(localized: "\(iconName) icon, \(colorName)")
        case .photo:
            return String(localized: "Photo")
        case nil:
            return String(localized: "No icon yet")
        }
    }
}
