import AppKit
import SwiftUI

/// A set of colors for the highlighted differences, each with a light and a dark value.
/// The intensity slider blends the tinted backgrounds toward the window background (lower)
/// or past their color (higher); strokes, signs and the minimap keep their full color.
struct DiffPalette: Identifiable, Equatable {
    struct Pair: Equatable { var light: UInt32; var dark: UInt32 }

    let id: String
    var changeBackground, changeSelected, changeGutter, changeWord, changeWordSelected, changeAccent: Pair
    var deletionBackground, deletionSelected, deletionGutter, deletionWord, deletionAccent, deletionLine: Pair
    var insertionBackground, insertionSelected, insertionWord, insertionAccent: Pair

    var title: String {
        switch id {
        case "sea": return L("Breeze")
        case "clear": return "Roccobot"
        default: return L("Classic")
        }
    }

    var summary: String {
        switch id {
        case "sea": return L("Teal for lines that differ, rose for lines only in A, lime for lines only in B.")
        case "clear": return L("Blue, orange and bluish green: told apart by most people with color blindness.")
        default: return L("Blue for lines that differ, red for lines only in A, green for lines only in B.")
        }
    }

    /// The classic palette: deep blue, red and green highlights.
    static let classic = DiffPalette(
        id: "classic",
        changeBackground: .init(light: 0xEDF7FF, dark: 0x091C2D), changeSelected: .init(light: 0xCFE0F7, dark: 0x04233F),
        changeGutter: .init(light: 0xDFF0FF, dark: 0x0E2945), changeWord: .init(light: 0xDAE9FB, dark: 0x18314B),
        changeWordSelected: .init(light: 0xB0D6FF, dark: 0x2B4661), changeAccent: .init(light: 0x5CA0E7, dark: 0x01448D),
        deletionBackground: .init(light: 0xFFEAE8, dark: 0x33120F), deletionSelected: .init(light: 0xF1DAD8, dark: 0x46140F),
        deletionGutter: .init(light: 0xFFEAEA, dark: 0x41110F), deletionWord: .init(light: 0xFFC9C3, dark: 0x5C2219),
        deletionAccent: .init(light: 0xD68C83, dark: 0x761613), deletionLine: .init(light: 0xE47C79, dark: 0x621513),
        insertionBackground: .init(light: 0xDFFEE5, dark: 0x0C2610), insertionSelected: .init(light: 0xC2F0CC, dark: 0x15401D),
        insertionWord: .init(light: 0xB2EEC0, dark: 0x1D4D26), insertionAccent: .init(light: 0x53C665, dark: 0x20692B))

    /// Built from a background and an accent per kind; the other tints are mixed from them.
    static func derived(id: String, change: (Pair, Pair), deletion: (Pair, Pair), insertion: (Pair, Pair)) -> DiffPalette {
        func mix(_ bg: Pair, _ accent: Pair, _ t: Double) -> Pair {
            Pair(light: Mix.hex(bg.light, accent.light, t), dark: Mix.hex(bg.dark, accent.dark, t))
        }
        return DiffPalette(
            id: id,
            changeBackground: change.0, changeSelected: mix(change.0, change.1, 0.20), changeGutter: mix(change.0, change.1, 0.10),
            changeWord: mix(change.0, change.1, 0.22), changeWordSelected: mix(change.0, change.1, 0.42), changeAccent: change.1,
            deletionBackground: deletion.0, deletionSelected: mix(deletion.0, deletion.1, 0.18), deletionGutter: mix(deletion.0, deletion.1, 0.08),
            deletionWord: mix(deletion.0, deletion.1, 0.30), deletionAccent: deletion.1, deletionLine: deletion.1,
            insertionBackground: insertion.0, insertionSelected: mix(insertion.0, insertion.1, 0.18),
            insertionWord: mix(insertion.0, insertion.1, 0.30), insertionAccent: insertion.1)
    }

    static let sea = derived(id: "sea",
        change: (.init(light: 0xE4F6F1, dark: 0x0C2925), .init(light: 0x2F9C86, dark: 0x2A8C78)),
        deletion: (.init(light: 0xFBE6EE, dark: 0x34121F), .init(light: 0xC8507F, dark: 0xA3365F)),
        insertion: (.init(light: 0xEEF7DC, dark: 0x1C280C), .init(light: 0x7FA83A, dark: 0x5E8124)))

    /// Okabe-Ito colors, chosen to stay distinct with the common kinds of color blindness.
    static let clear = derived(id: "clear",
        change: (.init(light: 0xE6F0FA, dark: 0x0A2034), .init(light: 0x0072B2, dark: 0x3A8FD0)),
        deletion: (.init(light: 0xFDEBDD, dark: 0x3A1C08), .init(light: 0xD55E00, dark: 0xC8692A)),
        insertion: (.init(light: 0xDFF4EC, dark: 0x082A20), .init(light: 0x009E73, dark: 0x1F9C78)))

    /// Roccobot (the high-legibility colors) comes first and is the default.
    static let all = [clear, classic, sea]
    static func named(_ id: String) -> DiffPalette { all.first { $0.id == id } ?? clear }
}

enum Mix {
    static func rgb(_ v: UInt32) -> (Double, Double, Double) {
        (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
    }

    /// The relative luminance the contrast of WCAG is made of.
    static func luminance(_ v: UInt32) -> Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let (r, g, b) = rgb(v)
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    static func hex(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        let x = rgb(a), y = rgb(b)
        func c(_ p: Double, _ q: Double) -> UInt32 { UInt32(max(0, min(255, ((p + (q - p) * t) * 255).rounded()))) }
        return c(x.0, y.0) << 16 | c(x.1, y.1) << 8 | c(x.2, y.2)
    }

    /// A light/dark color whose tint is blended with the window background by `intensity`.
    static func color(_ pair: DiffPalette.Pair, intensity: Double, base: DiffPalette.Pair) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let v = hex(dark ? base.dark : base.light, dark ? pair.dark : pair.light, intensity)
            let (r, g, b) = rgb(v)
            return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        })
    }
}
