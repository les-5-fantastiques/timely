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

#Preview {
    IconsView()
        .environment(TimelyStore.mock())
}
