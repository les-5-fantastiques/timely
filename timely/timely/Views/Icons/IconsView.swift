//
//  IconsView.swift
//  timely
//
//  Keyword → icon rules.
//

import SwiftUI

struct IconsView: View {
    @Environment(TimelyStore.self) private var store
    @State private var isAddingRule = false
    @State private var showSaved = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Write one of these words in the Calendar.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)

                    if store.rules.isEmpty {
                        ContentUnavailableView {
                            Label("No icons yet", systemImage: "square.grid.2x2")
                        } description: {
                            Text("Add an icon and the words that go with it.")
                        }
                    }

                    ForEach(store.rules) { rule in
                        NavigationLink(value: rule) {
                            RuleRow(rule: rule)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        isAddingRule = true
                    } label: {
                        Label("Add an icon", systemImage: "plus")
                    }
                    .buttonStyle(OutlinedButtonStyle())

                    // The parents' photos that replace one of the app's icons everywhere.
                    if !store.symbolPhotos.isEmpty {
                        Text("Your photos for icons")
                            .font(.headline)
                            .padding(.top, 8)
                        Text("Every event that would get this icon shows your photo instead.")
                            .font(.subheadline)
                            .foregroundStyle(Palette.secondaryText)
                        ForEach(store.symbolPhotos.keys.sorted(), id: \.self) { symbol in
                            if let photo = store.symbolPhotos[symbol] {
                                SymbolPhotoRow(symbol: symbol, photo: photo) {
                                    store.removeSymbolPhoto(for: symbol)
                                }
                            }
                        }
                    }

                    // The built-in icons used when none of the rules above fits.
                    NavigationLink {
                        AutoIconsView()
                    } label: {
                        Label("Automatic icons", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(OutlinedButtonStyle())

                    // Sends the rules to the watch.
                    Button {
                        Task {
                            await store.syncNow()
                            showSaved = true
                        }
                    } label: {
                        if store.isSyncing {
                            ProgressView().tint(.white)
                        } else {
                            Label(showSaved ? "Saved" : "Save", systemImage: "checkmark")
                        }
                    }
                    .buttonStyle(FilledButtonStyle())
                    .disabled(store.isSyncing)
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .background { Color(.systemGroupedBackground).ignoresSafeArea() }
            .navigationTitle("Icons")
            .navigationDestination(for: IconRule.self) { rule in
                RuleEditorView(rule: rule)
            }
            .sheet(isPresented: $isAddingRule) {
                NavigationStack {
                    RuleEditorView(rule: nil)
                }
            }
            .onChange(of: store.rules) {
                showSaved = false
            }
        }
    }
}

private struct RuleRow: View {
    let rule: IconRule

    var body: some View {
        HStack(spacing: 14) {
            EventIconView(source: rule.icon, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.name)
                    .font(.headline)
                Text(rule.keywords.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .card()
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(rule.name). Words: \(rule.keywords.joined(separator: ", "))"))
        .accessibilityHint(Text("Opens this icon"))
    }
}

/// "Soccer ball → your photo", with a button to get the app's icon back.
private struct SymbolPhotoRow: View {
    let symbol: String
    let photo: IconSource
    let onRemove: () -> Void

    /// The icon's usual color, from the automatic icons or the presets.
    private var symbolColorHex: String {
        AutoIcons.category(forSymbol: symbol)?.color.hex
            ?? IconCatalog.choice(forSymbol: symbol)?.defaultColor.hex
            ?? Palette.cyan.hex
    }

    var body: some View {
        HStack(spacing: 12) {
            EventIconView(source: .symbol(name: symbol, colorHex: symbolColorHex), size: 44)
            Image(systemName: "arrow.right")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Palette.secondaryText)
                .accessibilityHidden(true)
            EventIconView(source: photo, size: 44)
            Text(IconCatalog.name(forSymbol: symbol))
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Use icon", action: onRemove)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.action)
                .accessibilityHint(Text("Shows the app's icon again instead of your photo"))
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("\(IconCatalog.name(forSymbol: symbol)) icon replaced by your photo"))
    }
}

#Preview {
    IconsView()
        .environment(TimelyStore.mock())
}
