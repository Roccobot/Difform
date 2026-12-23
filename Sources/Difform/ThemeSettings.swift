import AppKit
import SwiftUI

/// Settings › Colors: the color schemes, each with a preview in both themes and its own
/// intensity slider.
struct ThemeSettings: View {
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        Form {
            ForEach(Array(DiffPalette.all.enumerated()), id: \.element.id) { index, palette in
                Section {
                    // One palette reads as one block: no lines between its rows.
                    PaletteRows(palette: palette)
                } header: {
                    if index == 0 {
                        Text(L("Choose the color scheme for Difform's interface and for the highlighted lines. Each scheme has its own intensity slider."))
                            .font(.callout).foregroundStyle(Theme.secondaryText)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// One palette in its own section: the choice, the previews of both themes, its intensity.
struct PaletteRows: View {
    let palette: DiffPalette
    @ObservedObject var prefs = Prefs.shared
    @State private var hovering = false

    private var selected: Bool { prefs.diffPalette == palette.id }
    private var intensity: Binding<Double> {
        Binding(get: { prefs.intensity(for: palette.id) },
                set: { prefs.highlightIntensity[palette.id] = ($0 * 100).rounded() / 100 })
    }

    /// One row of the form, so no separator lines cut the palette into pieces.
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
        Button { prefs.diffPalette = palette.id } label: {
            HStack(spacing: 10) {
                NativeRadio(on: selected) { prefs.diffPalette = palette.id }
                VStack(alignment: .leading, spacing: 2) {
                    Text(palette.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
                    Text(palette.summary).font(.callout).foregroundStyle(Theme.secondaryText)
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        HStack(spacing: 10) {
            PalettePreview(palette: palette, intensity: intensity.wrappedValue, dark: false)
            PalettePreview(palette: palette, intensity: intensity.wrappedValue, dark: true)
        }
        HStack(spacing: 10) {
            Text(L("Highlight intensity"))
            Slider(value: intensity, in: Prefs.intensityRange)
                .accessibilityLabel(L("Highlight intensity"))
            Text("\(Int((intensity.wrappedValue * 100).rounded()))%")
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 44, alignment: .trailing)
            Button(L("Reset")) { prefs.highlightIntensity[palette.id] = nil }
                .disabled(prefs.highlightIntensity[palette.id] == nil)
        }
        }
        .padding(.vertical, 4)
        // Under the pointer the whole palette lights up, and a click anywhere on it chooses it
        // (the slider and the button keep their own clicks).
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.primary.opacity(hovering ? 0.07 : 0)))
        .padding(-8)
        .contentShape(Rectangle())
        .onTapGesture { prefs.diffPalette = palette.id }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// Four sample rows (unchanged, changed, removed, added), drawn with fixed colors for one theme.
struct PalettePreview: View {
    let palette: DiffPalette
    let intensity: Double
    let dark: Bool

    private func c(_ v: UInt32) -> Color {
        let (r, g, b) = Mix.rgb(v)
        return Color(red: r, green: g, blue: b)
    }
    private var fondo: UInt32 { dark ? 0x1E1E1E : 0xFCFBF8 }
    private func tint(_ p: DiffPalette.Pair) -> Color { c(Mix.hex(fondo, dark ? p.dark : p.light, intensity)) }
    private func solid(_ p: DiffPalette.Pair) -> Color { c(dark ? p.dark : p.light) }

    var body: some View {
        let text = c(dark ? 0xE5E5E5 : 0x1A1C1B)
        VStack(spacing: 0) {
            row("  ", L("Same line"), bg: .clear, sign: .clear, text: text)
            row("~", L("Line with differences between A and B"), bg: tint(palette.changeBackground), sign: solid(palette.changeAccent), text: text,
                word: tint(palette.changeWord))
            row("+", L("Line only in A"), bg: tint(palette.deletionBackground), sign: solid(palette.deletionAccent), text: text)
            row("+", L("Line only in B"), bg: tint(palette.insertionBackground), sign: solid(palette.insertionAccent), text: text)
        }
        .background(c(fondo))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(c(dark ? 0x3A3A3A : 0xDAD9D5)))
        .frame(maxWidth: .infinity)
    }

    private func row(_ sign: String, _ label: String, bg: Color, sign signColor: Color, text: Color, word: Color? = nil) -> some View {
        HStack(spacing: 6) {
            Text(sign).font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundStyle(signColor).frame(width: 12)
            if let word {
                Text(label).font(.system(size: 11)).foregroundStyle(text)
                    .padding(.horizontal, 2).background(RoundedRectangle(cornerRadius: 2).fill(word))
            } else {
                Text(label).font(.system(size: 11)).foregroundStyle(text)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(bg)
    }
}

/// The macOS radio button itself (AppKit), so it looks and behaves like every other one.
struct NativeRadio: NSViewRepresentable {
    let on: Bool
    let choose: () -> Void

    final class Coordinator: NSObject {
        var choose: () -> Void
        init(choose: @escaping () -> Void) { self.choose = choose }
        @objc func clicked(_ sender: NSButton) { choose() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(choose: choose) }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(radioButtonWithTitle: "", target: context.coordinator, action: #selector(Coordinator.clicked(_:)))
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.choose = choose
        button.state = on ? .on : .off
    }
}
