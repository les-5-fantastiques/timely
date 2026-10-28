//
//  AutoIconsView.swift
//  timely
//
//  Shows the parents the built-in automatic icons and the words that pick them.
//

import SwiftUI

struct AutoIconsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("When no icon of yours fits, the app picks the closest one from this list. The event's title counts first, then its place, then its notes.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)

                ForEach(AutoIcons.all) { category in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(category.name)
                            .font(.headline)
                        ForEach(category.matches, id: \.symbol) { match in
                            AutoIconRow(match: match, colorHex: category.color.hex)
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
    }
}

private struct AutoIconRow: View {
    let match: AutoIconMatch
    let colorHex: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            EventIconView(source: .symbol(name: match.symbol, colorHex: colorHex), size: 36)
            Text(match.keywords.joined(separator: ", "))
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Words: \(match.keywords.joined(separator: ", "))"))
    }
}

#Preview {
    NavigationStack {
        AutoIconsView()
    }
    .environment(TimelyStore.mock())
}
