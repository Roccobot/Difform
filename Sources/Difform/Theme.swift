import AppKit
import SwiftUI
import DifformCore

/// Every color of the app, each with a light and a dark value that follow the system
/// appearance (or the one forced in Settings).
/// - Difference highlights: one set per palette (DiffPalette), light and dark.
/// - Accent: #43B59E in both themes.
/// - Surfaces, text and lines: the owner's design system tokens (roccobot.github.io/design).
enum Theme {
    static func ns(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let v = isDark ? dark : light
            return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: alpha)
        }
    }

    private static func dynamic(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(nsColor: ns(light, dark, alpha: alpha))
    }

    // MARK: Difference highlights (the chosen palette, at the chosen intensity)

    /// Set by Prefs: the highlight palette and how strong its tinted backgrounds are.
    nonisolated(unsafe) static var palette = DiffPalette.clear { didSet { cache = nil } }
    nonisolated(unsafe) static var intensity: Double = 1 { didSet { cache = nil } }
    /// Changes whenever the palette or the intensity does, so cached views know to redraw.
    static var paletteKey: String { "\(palette.id)@\(Int(intensity * 100))" }

    /// White or near black (#1A1C1B), whichever contrasts more with a fill of this luminance.
    static func whiteReads(onLuminance y: Double) -> Bool { 1.05 / (y + 0.05) >= (y + 0.05) / (0.0105 + 0.05) }
    static let nearBlack = NSColor(srgbRed: 0.10, green: 0.11, blue: 0.11, alpha: 1)

    struct Resolved {
        var changeLabel, deletionLabel, insertionLabel: Color
        var changeBackground, changeSelected, changeGutter, changeWord, changeWordSelected, changeAccent: Color
        var deletionBackground, deletionSelected, deletionGutter, deletionWord, deletionAccent, deletionLine: Color
        var insertionBackground, insertionSelected, insertionWord, insertionAccent: Color
    }

    nonisolated(unsafe) private static var cache: Resolved?
    private static let fondo = DiffPalette.Pair(light: 0xFCFBF8, dark: 0x1E1E1E)

    private static var resolved: Resolved {
        if let cache { return cache }
        let p = palette, t = intensity
        func tint(_ c: DiffPalette.Pair) -> Color { Mix.color(c, intensity: t, base: fondo) }
        func solid(_ c: DiffPalette.Pair) -> Color { Mix.color(c, intensity: 1, base: c) }
        func label(_ c: DiffPalette.Pair) -> Color {
            Color(nsColor: NSColor(name: nil) { appearance in
                let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return whiteReads(onLuminance: Mix.luminance(dark ? c.dark : c.light)) ? .white : nearBlack
            })
        }
        let r = Resolved(
            changeLabel: label(p.changeAccent), deletionLabel: label(p.deletionAccent), insertionLabel: label(p.insertionAccent),
            changeBackground: tint(p.changeBackground), changeSelected: tint(p.changeSelected), changeGutter: tint(p.changeGutter),
            changeWord: tint(p.changeWord), changeWordSelected: tint(p.changeWordSelected), changeAccent: solid(p.changeAccent),
            deletionBackground: tint(p.deletionBackground), deletionSelected: tint(p.deletionSelected), deletionGutter: tint(p.deletionGutter),
            deletionWord: tint(p.deletionWord), deletionAccent: solid(p.deletionAccent), deletionLine: solid(p.deletionLine),
            insertionBackground: tint(p.insertionBackground), insertionSelected: tint(p.insertionSelected),
            insertionWord: tint(p.insertionWord), insertionAccent: solid(p.insertionAccent))
        cache = r
        return r
    }

    static var changeBackground: Color { resolved.changeBackground }
    static var changeSelected: Color { resolved.changeSelected }
    static var changeGutter: Color { resolved.changeGutter }
    static var changeWord: Color { resolved.changeWord }
    static var changeWordSelected: Color { resolved.changeWordSelected }
    static var changeAccent: Color { resolved.changeAccent }
    static var deletionBackground: Color { resolved.deletionBackground }
    static var deletionSelected: Color { resolved.deletionSelected }
    static var deletionGutter: Color { resolved.deletionGutter }
    static var deletionWord: Color { resolved.deletionWord }
    static var deletionAccent: Color { resolved.deletionAccent }
    static var deletionLine: Color { resolved.deletionLine }
    static var insertionBackground: Color { resolved.insertionBackground }
    static var insertionSelected: Color { resolved.insertionSelected }
    static var insertionWord: Color { resolved.insertionWord }
    static var insertionAccent: Color { resolved.insertionAccent }

    // MARK: Accent (#43B59E) and design system tokens

    /// The key accent: badges, selections, active toggles, agent activity.
    static let nsAccent = ns(0x43B59E, 0x43B59E)
    static let accent = Color(nsColor: nsAccent)
    /// Text and glyphs on the filled accent (token contenuto-su-accento on turchese).
    static let onAccent = dynamic(0x00382F, 0x00382F)
    /// Accent you read: links, highlighted values (token testo-accento).
    static let nsAccentText = ns(0x0B6B5B, 0x4FD9BE)
    static let accentText = Color(nsColor: nsAccentText)
    /// Soft accent surface (tokens menta-chiaro and glifo-tondo-traslucido).
    static let nsAccentSoft = ns(0xEBFFF7, 0x004247)
    static let accentSoft = Color(nsColor: nsAccentSoft)

    // The dark theme uses the neutral greys of macOS (window #1E1E1E), like the Settings window.
    static let nsBackground = ns(0xFCFBF8, 0x1E1E1E)                // fondo
    static let background = Color(nsColor: nsBackground)
    static let surface = dynamic(0xFFFEFC, 0x232323)                  // superficie
    /// The bars (paths, bottom bar, minimap), mirrored between the themes: the light bar is
    /// about 4% darker than the page, the dark bar about 3% lighter (the grey of the Settings
    /// window's sections).
    static let barBackground = dynamic(0xF3F1EE, 0x262626)            // superficie-scheda
    static let surfaceHigh = dynamic(0xEDECE8, 0x333333)              // superficie-alta
    static let nsText = ns(0x1A1C1B, 0xE5E5E5)                         // testo
    static let text = Color(nsColor: nsText)
    static let secondaryText = dynamic(0x5B6360, 0xA8A8A8)            // testo-secondario
    static let outline = dynamic(0x79817D, 0x8E8E8E)                  // contorno
    static let divider = dynamic(0xDAD9D5, 0x3A3A3A)                  // linea
    /// The boxes of keyboard shortcuts in running text (KeyCaps).
    static let nsKeyCapFill = ns(0xEDECE8, 0x333333)
    static let nsKeyCapEdge = ns(0xD2D0CB, 0x4A4A4A)
    static let error = dynamic(0xB3261E, 0xF2B8B5)                    // errore
    /// Push buttons: fill, fill under the pointer, fill while pressed, outline. Light: white
    /// with a cool grey outline and a soft shadow; dark: greys.
    static let buttonFill = dynamic(0xFFFFFF, 0x333333)
    static let buttonHover = dynamic(0xF3F4F4, 0x3D3D3D)
    static let buttonPressed = dynamic(0xE6E8E8, 0x474747)
    static let buttonStroke = dynamic(0xCFD2D2, 0x4F4F4F)
    /// Recent comparisons, per palette: fill, fill under the pointer, the edge on the left,
    /// icons and arrows. Roccobot is built on #00727B, Classic on a soft indigo, Breeze on sage.
    /// The dark fills mix about 30% of the edge into the page (40% under the pointer), so the
    /// row stands out from #1E1E1E.
    static func recentColors(palette: String) -> (fill: Color, hover: Color, edge: Color, ink: Color) {
        switch palette {
        case "classic":
            return (dynamic(0xE6E6F5, 0x33354F), dynamic(0xD9D9EF, 0x3A3C5F),
                    dynamic(0x5257A6, 0x6469C0), dynamic(0x5257A6, 0xA4A8EC))
        case "sea":
            return (dynamic(0xE4EEE4, 0x314134), dynamic(0xD5E5D5, 0x37473C),
                    dynamic(0x4F7D57, 0x5E9468), dynamic(0x4F7D57, 0x9CCBA4))
        default:
            return (dynamic(0xDCEDEE, 0x15373A), dynamic(0xC9E3E5, 0x124043),
                    dynamic(0x00727B, 0x12939C), dynamic(0x00727B, 0x5CC3CB))
        }
    }
    static let gutterText = outline

    static let badge = accent
    static let agentAccent = accent
    static let agentBackground = accentSoft
    /// The person's notes (Bivio-05): amber, so they never read as the agent's teal.
    static let noteFill = dynamic(0xFFF5DB, 0x3D3017)
    static let noteFillActive = dynamic(0xFFE29A, 0x5C4415)          // the note being written
    static let noteEdge = dynamic(0xD99E33, 0xDBA13D)
    static let noteMark = dynamic(0xFFDB8C, 0x8C661F)
    /// The words an agent's note is about.
    static let agentMark = dynamic(0xB7E6DB, 0x1F5C52)

    static let startPane = dynamic(0xFFFFFF, 0x28292C)
    static let startHover = dynamic(0xEFF2F4, 0x34363A)
    static let startOutline = dynamic(0x999E9D, 0x7E8386)
    static let startSelection = dynamic(0x087F77, 0x53DCC2)
    static let startFieldFocus = dynamic(0x60696D, 0xB9BABC)

    private static let sideA = dynamic(0x2E5396, 0x93B7F6)
    private static let sideB = dynamic(0x5C438A, 0xC9B2F0)
    private static let textA = ns(0x2E466D, 0xC1D3F0)
    private static let textB = ns(0x56436B, 0xDACEDF)

    static func sideBadge(_ side: Side) -> Color { side == .left ? sideA : sideB }
    static func sideText(_ side: Side?) -> Color { Color(nsColor: nsSideText(side)) }

    static func nsSideText(_ side: Side?) -> NSColor {
        switch side {
        case .left: return textA
        case .right: return textB
        case nil: return nsText
        }
    }

    // MARK: Lookups

    static func background(_ kind: ChangeKind, selected: Bool) -> Color {
        switch kind {
        case .equal: return .clear
        case .change: return selected ? changeSelected : changeBackground
        case .deletion: return selected ? deletionSelected : deletionBackground
        case .insertion: return selected ? insertionSelected : insertionBackground
        }
    }

    /// The tint of the line-number column of an unselected block, a step darker than the block.
    static func gutter(_ kind: ChangeKind) -> Color {
        switch kind {
        case .equal: return .clear
        case .change: return changeGutter
        case .deletion: return deletionGutter
        case .insertion: return insertionBackground
        }
    }

    static func word(_ kind: ChangeKind, selected: Bool) -> Color {
        switch kind {
        case .deletion: return deletionWord
        case .insertion: return insertionWord
        default: return selected ? changeWordSelected : changeWord
        }
    }

    static func accent(_ kind: ChangeKind) -> Color {
        switch kind {
        case .equal: return .clear
        case .change: return changeAccent
        case .deletion: return deletionAccent
        case .insertion: return insertionAccent
        }
    }

    /// The number and the sign of a line on its kind's full color, in the selected difference.
    static func onAccent(_ kind: ChangeKind) -> Color {
        switch kind {
        case .equal: return text
        case .change: return resolved.changeLabel
        case .deletion: return resolved.deletionLabel
        case .insertion: return resolved.insertionLabel
        }
    }

    /// The merge arrows take the row's own hue, a step brighter (dark theme) or deeper (light
    /// theme) than its background, so they belong to the row and still stand out from it.
    static func mergeFill(_ kind: ChangeKind) -> Color {
        let base = palette
        let pair: DiffPalette.Pair
        switch kind {
        case .deletion: pair = base.deletionAccent
        case .insertion: pair = base.insertionAccent
        default: pair = base.changeAccent
        }
        return Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let (r, g, b) = Mix.rgb(dark ? pair.dark : pair.light)
            let c = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            c.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            return dark ? NSColor(hue: h, saturation: s * 0.85, brightness: min(1, v * 1.45 + 0.08), alpha: 1)
                        : NSColor(hue: h, saturation: min(1, s * 1.1), brightness: v * 0.86, alpha: 1)
        })
    }

    /// The arrow on that fill: the row's dark background in the dark theme, white in the light one.
    static func mergeGlyph(_ kind: ChangeKind) -> Color {
        let dark = background(kind, selected: false)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(dark).withAlphaComponent(1)
                : NSColor.white
        })
    }

    /// Code colors, readable on the row backgrounds of both themes.
    static func syntax(_ kind: SyntaxKind) -> Color {
        switch kind {
        case .comment: return syntaxComment
        case .string: return syntaxString
        case .number: return syntaxNumber
        case .keyword: return syntaxKeyword
        case .tag, .key: return syntaxTag
        case .attribute: return syntaxAttribute
        case .heading: return syntaxKeyword
        case .meta: return syntaxComment
        case .emphasis: return syntaxString
        }
    }
    private static let syntaxComment = dynamic(0x6E7773, 0x8E8E8E)
    private static let syntaxString = dynamic(0xA3501A, 0xE6A26C)
    private static let syntaxNumber = dynamic(0x8A3FA0, 0xC9A3E6)
    private static let syntaxKeyword = dynamic(0x0B6B5B, 0x4FD9BE)
    private static let syntaxTag = dynamic(0x1F5FA8, 0x82B6F2)
    private static let syntaxAttribute = dynamic(0x8A5A00, 0xE3C27A)

    /// The thin line drawn where a block has no lines on one side.
    static func line(_ kind: ChangeKind) -> Color {
        kind == .deletion ? deletionLine : accent(kind)
    }

    /// What a sign in the gutter means, for its tooltip.
    static func markerMeaning(_ kind: ChangeKind, sign: String) -> String {
        switch kind {
        case .change: return L("~ line with differences between A and B")
        case .deletion: return LF("%@ line only in A", sign)
        case .insertion: return LF("%@ line only in B", sign)
        case .equal: return ""
        }
    }

    /// The sign in the gutter: a line only on one side is added there, in A as in B, and has the
    /// + on its side (Segni-01). The unified view keeps − and +, as a unified diff does.
    static func marker(_ kind: ChangeKind) -> String {
        switch kind {
        case .equal: return " "
        case .change: return "~"
        case .deletion, .insertion: return "+"
        }
    }
}
