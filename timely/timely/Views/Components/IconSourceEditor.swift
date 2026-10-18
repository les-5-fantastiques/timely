//
//  IconSourceEditor.swift
//  timely
//
//  The "Icon | Photo" picker from the Figma design. Used both for a single
//  event and for a keyword rule.
//

import SwiftUI
import PhotosUI

struct IconSourceEditor: View {
    @Binding var source: IconSource?

    @Environment(TimelyStore.self) private var store
    @State private var mode: Mode
    @State private var pickerItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoFailed = false

    enum Mode: Hashable {
        case icon
        case photo
    }

    init(source: Binding<IconSource?>) {
        _source = source
        if case .photo = source.wrappedValue {
            _mode = State(initialValue: .photo)
        } else {
            _mode = State(initialValue: .icon)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            ModeSwitcher(mode: $mode)

            switch mode {
            case .icon:
                iconSection
            case .photo:
                photoSection
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
        .alert("The photo could not be added", isPresented: $photoFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try another photo.")
        }
    }

    // MARK: Icon

    @ViewBuilder
    private var iconSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Icon")
                .font(.headline)
            IconGrid(selectedSymbol: selectedSymbol, colorHex: source?.colorHex) { choice, symbol in
                // Switching between variants of the same icon keeps the chosen color.
                let keepsColor = choice.contains(selectedSymbol)
                let colorHex = keepsColor ? (source?.colorHex ?? choice.defaultColor.hex) : choice.defaultColor.hex
                source = .symbol(name: symbol, colorHex: colorHex)
            }
        }
        .card()

        if case .symbol = source {
            VStack(alignment: .leading, spacing: 12) {
                Text("Color")
                    .font(.headline)
                ColorPalettePicker(selectedHex: source?.colorHex) { color in
                    source = source?.withColor(color.hex)
                }
            }
            .card()
        }
    }

    private var selectedSymbol: String? {
        if case .symbol(let name, _) = source { return name }
        return nil
    }

    // MARK: Photo

    @ViewBuilder
    private var photoSection: some View {
        if case .photo = source {
            VStack(spacing: 16) {
                EventIconView(source: source, size: 120)
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Change photo", systemImage: "photo.on.rectangle")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(.tertiarySystemFill))
                        }
                }
                .disabled(isLoadingPhoto)
            }
            .card()

            VStack(alignment: .leading, spacing: 12) {
                Text("Ring color")
                    .font(.headline)
                ColorPalettePicker(selectedHex: source?.colorHex) { color in
                    source = source?.withColor(color.hex)
                }
            }
            .card()
        } else {
            VStack(spacing: 12) {
                Image(systemName: "photo.badge.plus")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Palette.action)
                    .frame(width: 64, height: 64)
                    .background { Circle().fill(Color(.tertiarySystemFill)) }
                    .accessibilityHidden(true)
                Text("Add a photo")
                    .font(.headline)
                Text("A person, a place, anything she knows.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                    .multilineTextAlignment(.center)
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    if isLoadingPhoto {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Label("Choose from gallery", systemImage: "photo.on.rectangle")
                    }
                }
                .buttonStyle(FilledButtonStyle())
                .disabled(isLoadingPhoto)
            }
            .frame(maxWidth: .infinity)
            .card(padding: 20)
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer {
            isLoadingPhoto = false
            pickerItem = nil
        }
        do {
            guard
                let data = try await item.loadTransferable(type: Data.self),
                let thumbnail = ImageProcessing.squareThumbnail(from: data)
            else {
                photoFailed = true
                return
            }
            let fileName = try store.savePhoto(thumbnail)
            // Keep the ring color the parents already chose, otherwise default to blue.
            source = .photo(fileName: fileName, colorHex: source?.colorHex ?? Palette.cyan.hex)
        } catch {
            photoFailed = true
        }
    }
}

// MARK: - Icon | Photo switcher

private struct ModeSwitcher: View {
    @Binding var mode: IconSourceEditor.Mode

    var body: some View {
        HStack(spacing: 4) {
            segment(.icon, title: "Icon", systemImage: "square.grid.2x2.fill")
            segment(.photo, title: "Photo", systemImage: "photo.fill")
        }
        .padding(4)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        }
    }

    private func segment(_ value: IconSourceEditor.Mode, title: LocalizedStringKey, systemImage: String) -> some View {
        let isSelected = mode == value
        return Button {
            mode = value
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isSelected ? Color.black : Color.clear)
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Icon grid

struct IconGrid: View {
    let selectedSymbol: String?
    /// Color of the current icon, used to preview variants.
    var colorHex: String?
    /// The preset and the exact SF Symbol picked (main symbol or a variant).
    let onSelect: (IconChoice, String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var variantsChoice: IconChoice?

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: 10), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(IconCatalog.all) { choice in
                let isSelected = choice.contains(selectedSymbol)
                // A tile shows the variant the parents picked, otherwise the main symbol.
                let shownSymbol = isSelected ? (selectedSymbol ?? choice.symbol) : choice.symbol
                let shownColor = isSelected ? (colorHex ?? choice.defaultColor.hex) : choice.defaultColor.hex
                Button {
                    onSelect(choice, shownSymbol)
                } label: {
                    VStack(spacing: 6) {
                        EventIconView(
                            source: .symbol(name: shownSymbol, colorHex: shownColor),
                            size: 44
                        )
                        Text(choice.name)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isSelected ? Palette.action : .clear, lineWidth: 2.5)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(choice.name))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .overlay(alignment: .bottomTrailing) {
                    if !choice.variants.isEmpty {
                        VariantsBadge {
                            variantsChoice = choice
                        }
                        .accessibilityLabel(Text("More \(choice.name) icons"))
                    }
                }
            }
        }
        .sheet(item: $variantsChoice) { choice in
            SymbolVariantPicker(
                choice: choice,
                selectedSymbol: selectedSymbol,
                colorHex: choice.contains(selectedSymbol) ? (colorHex ?? choice.defaultColor.hex) : choice.defaultColor.hex
            ) { symbol in
                onSelect(choice, symbol)
            }
        }
    }
}

/// Small "+" in the bottom-right corner of a preset tile.
private struct VariantsBadge: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background { Circle().fill(Palette.action) }
                .overlay { Circle().strokeBorder(Color(.systemBackground), lineWidth: 2) }
                // Bigger touch area than the visible badge.
                .frame(width: 36, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Variant picker

/// SF Symbols with the same meaning as one preset, e.g. all the sports.
private struct SymbolVariantPicker: View {
    let choice: IconChoice
    let selectedSymbol: String?
    let colorHex: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(), spacing: 12), count: count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(choice.allSymbols, id: \.self) { symbol in
                        let isSelected = symbol == selectedSymbol
                        Button {
                            onSelect(symbol)
                            dismiss()
                        } label: {
                            EventIconView(source: .symbol(name: symbol, colorHex: colorHex), size: 56)
                                .padding(8)
                                .frame(maxWidth: .infinity)
                                .background {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Color(.tertiarySystemFill))
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(isSelected ? Palette.action : .clear, lineWidth: 2.5)
                                }
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(symbolSpokenName(symbol)))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding()
            }
            .navigationTitle(Text(choice.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// "figure.pool.swim" → "figure pool swim", good enough for VoiceOver.
    private func symbolSpokenName(_ symbol: String) -> String {
        symbol.replacingOccurrences(of: ".", with: " ")
    }
}

// MARK: - Color palette

struct ColorPalettePicker: View {
    let selectedHex: String?
    let onSelect: (PaletteColor) -> Void

    var body: some View {
        // Wraps onto several lines at large text sizes.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 40), spacing: 8)], spacing: 8) {
            ForEach(Palette.all) { color in
                let isSelected = color.hex.caseInsensitiveCompare(selectedHex ?? "") == .orderedSame
                Button {
                    onSelect(color)
                } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 32, height: 32)
                        .overlay {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .heavy))
                                    .foregroundStyle(.black)
                            }
                        }
                        .padding(3)
                        .overlay {
                            Circle()
                                .strokeBorder(isSelected ? Color.primary : .clear, lineWidth: 2)
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(color.name))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
