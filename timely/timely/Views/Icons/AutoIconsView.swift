//
//  AutoIconsView.swift
//  timely
//
//  Shows the parents the built-in automatic icons and the words that pick them.
//  Each icon can be customized: her own photo (a real soccer ball) or another
//  icon or color. The words stay the same.
//

import SwiftUI

struct AutoIconsView: View {
    @Environment(TimelyStore.self) private var store
    /// The icon being customized, by SF Symbol name.
    @State private var editing: AutoIconEdit?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("When no icon of yours fits, the app picks the closest one from this list. The event's title counts first, then its place, then its notes.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                Text("Tap an icon to use your own photo or another icon. The words stay the same.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)

                ForEach(AutoIcons.all) { category in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(category.name)
                            .font(.headline)
                        ForEach(category.matches, id: \.symbol) { match in
                            let original = IconSource.symbol(name: match.symbol, colorHex: category.color.hex)
                            let custom = store.symbolPhotos[match.symbol]
                            Button {
                                editing = AutoIconEdit(match: match, original: original, current: custom ?? original)
                            } label: {
                                AutoIconRow(match: match, icon: custom ?? original, isCustom: custom != nil)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .navigationTitle("Automatic icons")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { edit in
            NavigationStack {
                AutoIconEditor(edit: edit)
            }
        }
    }
}

/// Which automatic icon is being customized.
private struct AutoIconEdit: Identifiable {
    let match: AutoIconMatch
    /// The app's icon in its category color.
    let original: IconSource
    /// What events get now: the original, or the parents' version.
    let current: IconSource

    var id: String { match.symbol }
}

private struct AutoIconRow: View {
    let match: AutoIconMatch
    let icon: IconSource
    let isCustom: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            EventIconView(source: icon, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(match.keywords.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                if isCustom {
                    Label("Yours", systemImage: "person.crop.circle.badge.checkmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.action)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(isCustom
            ? "Your icon. Words: \(match.keywords.joined(separator: ", "))"
            : "\(IconCatalog.name(forSymbol: match.symbol)) icon. Words: \(match.keywords.joined(separator: ", "))"))
        .accessibilityHint(Text("Opens this icon to change it"))
    }
}

/// Her own version of one automatic icon: a photo, or another icon or color.
/// The words that pick it are shown but don't change.
private struct AutoIconEditor: View {
    let edit: AutoIconEdit

    @Environment(TimelyStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: IconSource?

    init(edit: AutoIconEdit) {
        self.edit = edit
        _draft = State(initialValue: edit.current)
    }

    private var isCustom: Bool {
        store.symbolPhotos[edit.match.symbol] != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 10) {
                    EventIconView(source: draft, size: 120)
                    Text(edit.match.keywords.joined(separator: ", "))
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.center)
                    Text("Events with these words get this icon, on the iPhone and on the watch.")
                        .font(.footnote)
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .card()

                IconSourceEditor(source: $draft)

                if isCustom {
                    Button(role: .destructive) {
                        store.setCustomIcon(nil, for: edit.match.symbol)
                        dismiss()
                    } label: {
                        Label("Use the app's icon again", systemImage: "arrow.uturn.backward")
                    }
                    .buttonStyle(OutlinedButtonStyle())
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .navigationTitle(IconCatalog.name(forSymbol: edit.match.symbol))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    store.setCustomIcon(draft ?? edit.original, for: edit.match.symbol)
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
    }
}

#Preview {
    NavigationStack {
        AutoIconsView()
    }
    .environment(TimelyStore.mock())
}
