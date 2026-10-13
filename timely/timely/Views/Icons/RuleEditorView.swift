//
//  RuleEditorView.swift
//  timely
//
//  Add or edit one keyword → icon rule.
//

import SwiftUI

struct RuleEditorView: View {
    /// `nil` when adding a new rule.
    private let existingRule: IconRule?

    @Environment(TimelyStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var keywordsText: String
    @State private var icon: IconSource?
    @State private var confirmDelete = false

    init(rule: IconRule?) {
        existingRule = rule
        _name = State(initialValue: rule?.name ?? "")
        _keywordsText = State(initialValue: rule?.keywords.joined(separator: ", ") ?? "")
        _icon = State(initialValue: rule?.icon)
    }

    private var keywords: [String] {
        keywordsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
    }

    /// Name shown in the list: what the parents typed, or the icon's name, or the first word.
    private var resolvedName: String {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !typed.isEmpty { return typed }
        if case .symbol(let symbol, _) = icon {
            let iconName = IconCatalog.name(forSymbol: symbol)
            if !iconName.isEmpty { return iconName }
        }
        return keywords.first?.capitalized ?? ""
    }

    private var canSave: Bool {
        !keywords.isEmpty && icon != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Words in the Calendar")
                        .font(.headline)
                    TextField("match, game, soccer", text: $keywordsText, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body)
                        .padding(12)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(.tertiarySystemFill))
                        }
                    Text("Put a comma between words.")
                        .font(.footnote)
                        .foregroundStyle(Palette.secondaryText)
                }
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Name")
                        .font(.headline)
                    TextField(resolvedName.isEmpty ? String(localized: "Sport") : resolvedName, text: $name)
                        .font(.body)
                        .padding(12)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(.tertiarySystemFill))
                        }
                }
                .card()

                IconSourceEditor(source: $icon)

                if let existingRule {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete this icon", systemImage: "trash")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .confirmationDialog("Delete this icon?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            store.deleteRule(existingRule)
                            dismiss()
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .navigationTitle(existingRule == nil ? "New icon" : resolvedName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if existingRule == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .fontWeight(.semibold)
                    .disabled(!canSave)
            }
        }
    }

    private func save() {
        guard let icon else { return }
        if var rule = existingRule {
            rule.name = resolvedName
            rule.keywords = keywords
            rule.icon = icon
            store.updateRule(rule)
        } else {
            store.addRule(IconRule(name: resolvedName, keywords: keywords, icon: icon))
        }
        dismiss()
    }
}

#Preview("New") {
    NavigationStack {
        RuleEditorView(rule: nil)
    }
    .environment(TimelyStore.mock())
}

#Preview("Edit") {
    NavigationStack {
        RuleEditorView(rule: TimelyStore.mockRules[0])
    }
    .environment(TimelyStore.mock())
}
