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
                ColorPalettePicker(selectedHex: source?.colorHex, preview: source) { color in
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
                ColorPalettePicker(selectedHex: source?.colorHex, preview: source) { color in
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

        usedPhotos
    }

    /// Photos already used for other events, reusable in a tap without the gallery.
    @ViewBuilder
    private var usedPhotos: some View {
        let fileNames = store.usedPhotos
        if !fileNames.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your photos")
                    .font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(fileNames, id: \.self) { fileName in
                            let isSelected = selectedPhoto == fileName
                            Button {
                                source = .photo(fileName: fileName, colorHex: source?.colorHex ?? Palette.cyan.hex)
                            } label: {
                                EventIconView(source: .photo(fileName: fileName, colorHex: source?.colorHex ?? Palette.cyan.hex), size: 60)
                                    .padding(3)
                                    .overlay {
                                        Circle().strokeBorder(isSelected ? Color.primary : .clear, lineWidth: 2)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Photo"))
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                }
            }
            .card()
        }
    }

    private var selectedPhoto: String? {
        if case .photo(let fileName, _) = source { return fileName }
        return nil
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

/// The palette, plus a last rainbow circle that opens the color wheel in a pop-up.
struct ColorPalettePicker: View {
    let selectedHex: String?
    /// The icon being colored, shown very big in the color wheel pop-up.
    var preview: IconSource? = nil
    let onSelect: (PaletteColor) -> Void

    @State private var showsWheel = false

    private let columns = [GridItem(.adaptive(minimum: 40), spacing: 8)]

    /// The rainbow circle shows as selected when the color was picked on the wheel.
    private var isCustomColorSelected: Bool {
        guard let selectedHex else { return false }
        return !Palette.isInPalette(selectedHex)
    }

    var body: some View {
        // Wraps onto several lines at large text sizes.
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Palette.all) { color in
                swatch(color)
            }
            rainbowButton
        }
        .fullScreenCover(isPresented: $showsWheel) {
            ColorWheelSheet(preview: preview, initialHex: selectedHex) { hex in
                onSelect(PaletteColor(hex: hex, name: String(localized: "Custom color")))
            }
        }
    }

    private func isSelected(_ color: PaletteColor) -> Bool {
        color.hex.caseInsensitiveCompare(selectedHex ?? "") == .orderedSame
    }

    private func swatch(_ color: PaletteColor) -> some View {
        Button {
            onSelect(color)
        } label: {
            circle(fill: color.color, isSelected: isSelected(color))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(color.name))
        .accessibilityAddTraits(isSelected(color) ? .isSelected : [])
    }

    private var rainbowButton: some View {
        Button {
            showsWheel = true
        } label: {
            circle(
                fill: AngularGradient(colors: ColorWheel.hueStops, center: .center),
                isSelected: isCustomColorSelected
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Color wheel"))
        .accessibilityHint(Text("Opens a color wheel to pick any color"))
        .accessibilityAddTraits(isCustomColorSelected ? .isSelected : [])
    }

    private func circle(fill: some ShapeStyle, isSelected: Bool) -> some View {
        Circle()
            .fill(fill)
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
}

// MARK: - Color wheel pop-up

/// Full screen, with only two things: a very big preview of the icon and the
/// color wheel, plus a big Save button. Dragging only changes this screen, so it
/// stays smooth; the color is saved once, on Save. Cancel changes nothing.
private struct ColorWheelSheet: View {
    let preview: IconSource?
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(TimelyStore.self) private var store
    @State private var hue: Double
    @State private var saturation: Double
    /// The photo, loaded once rather than at every move of the finger.
    @State private var photo: UIImage?

    init(preview: IconSource?, initialHex: String?, onSave: @escaping (String) -> Void) {
        self.preview = preview
        self.onSave = onSave
        // Starts on the current color, or on a vivid red.
        var hue: CGFloat = 0, saturation: CGFloat = 1, brightness: CGFloat = 0, alpha: CGFloat = 0
        if let initialHex {
            UIColor(Color(hex: initialHex)).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        }
        _hue = State(initialValue: hue)
        _saturation = State(initialValue: saturation)
    }

    private var color: Color {
        Color(hue: hue, saturation: saturation, brightness: 1)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: 16)
                bigIcon
                    .frame(width: 220, height: 220)
                    .accessibilityHidden(true)
                Spacer(minLength: 24)
                ColorWheel(hue: $hue, saturation: $saturation)
                    .frame(maxWidth: 320)
                    .padding(.horizontal, 24)
                Spacer(minLength: 24)
                Button {
                    onSave(ColorWheel.hex(hue: hue, saturation: saturation))
                    dismiss()
                } label: {
                    Text("Save")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(FilledButtonStyle())
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity)
            .background { Color(.systemGroupedBackground).ignoresSafeArea() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .task {
            if case .photo(let fileName, _) = preview {
                photo = UIImage(contentsOfFile: store.imageURL(for: fileName).path(percentEncoded: false))
            }
        }
    }

    /// The icon in the color under the finger: a black symbol on the color, or the photo with a ring.
    @ViewBuilder
    private var bigIcon: some View {
        switch preview {
        case .photo:
            Group {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color(.secondarySystemFill)
                }
            }
            .clipShape(Circle())
            .overlay { Circle().strokeBorder(color, lineWidth: 14) }
        case .symbol(let name, _):
            Circle()
                .fill(color)
                .overlay {
                    Image(systemName: name)
                        .font(.system(size: 100, weight: .bold))
                        .foregroundStyle(.black)
                }
        case nil:
            Circle().fill(color)
        }
    }
}

/// Drag anywhere on the wheel to pick any color: the angle sets the hue, the
/// distance from the center how vivid it is (white in the middle). Brightness
/// stays at full, so the black symbol on top is always easy to read.
private struct ColorWheel: View {
    @Binding var hue: Double
    @Binding var saturation: Double

    /// Clockwise from the right, like `AngularGradient`.
    static let hueStops: [Color] = stride(from: 0.0, through: 1.0, by: 1.0 / 12).map {
        Color(hue: $0, saturation: 1, brightness: 1)
    }

    var body: some View {
        GeometryReader { geometry in
            let radius = min(geometry.size.width, geometry.size.height) / 2
            ZStack {
                // Drawn once: it doesn't depend on the color, so dragging never redraws it.
                WheelBackground()
                marker(radius: radius)
            }
            .frame(width: radius * 2, height: radius * 2)
            .contentShape(.circle)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.location.x - radius, dy = value.location.y - radius
                        let angle = atan2(dy, dx) / (2 * .pi)
                        hue = angle < 0 ? angle + 1 : angle
                        saturation = min(hypot(dx, dy) / radius, 1)
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(Text("Color wheel"))
        .accessibilityHint(Text("Swipe up or down to change the color"))
        .accessibilityAdjustableAction { direction in
            // VoiceOver steps through 12 vivid colors around the wheel.
            let step = direction == .increment ? 1.0 / 12 : -1.0 / 12
            hue = (hue + step + 1).truncatingRemainder(dividingBy: 1)
            saturation = 1
        }
    }

    private func marker(radius: CGFloat) -> some View {
        Circle()
            .fill(Color(hue: hue, saturation: saturation, brightness: 1))
            .frame(width: 36, height: 36)
            .overlay { Circle().strokeBorder(.white, lineWidth: 4) }
            .shadow(color: .black.opacity(0.35), radius: 3)
            .position(
                x: radius + cos(hue * 2 * .pi) * saturation * radius,
                y: radius + sin(hue * 2 * .pi) * saturation * radius
            )
    }

    static func hex(hue: Double, saturation: Double) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(hue: hue, saturation: saturation, brightness: 1, alpha: 1).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }
}

/// The hues around, white fading out toward the edge: exactly the HSB saturation
/// at full brightness. Flattened into one image so it costs nothing to show.
private struct WheelBackground: View {
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors: ColorWheel.hueStops, center: .center))
            GeometryReader { geometry in
                Circle().fill(RadialGradient(
                    colors: [.white, .white.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: min(geometry.size.width, geometry.size.height) / 2
                ))
            }
        }
        .drawingGroup()
    }
}

#Preview("Color wheel") {
    ColorWheelSheet(preview: .symbol(name: "soccerball", colorHex: "#2EE05A"), initialHex: "#2EE05A") { _ in }
        .environment(TimelyStore.mock())
}
