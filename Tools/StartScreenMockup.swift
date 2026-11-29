// Draws mockups of the start screen (four layouts of the two drop areas, both themes) and of
// colors for the recent comparisons per palette.
// Usage: swift Tools/StartScreenMockup.swift layouts.png recents.png [supercircles.png] [badges.png]
import AppKit
import SwiftUI

func hex(_ v: UInt32) -> Color { Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255) }

struct P {
    var bg, bar, surface, high, text, secondary, line, accent, onAccent, button, buttonLine: Color
    var recentFill, recentEdge, recentInk: Color
    var dark: Bool
    static let light = P(bg: hex(0xFCFBF8), bar: hex(0xF3F1EE), surface: hex(0xFFFFFF), high: hex(0xEDECE8), text: hex(0x1A1C1B),
                         secondary: hex(0x5B6360), line: hex(0xCFCDC8), accent: hex(0x43B59E), onAccent: hex(0xFCFBF8),
                         button: hex(0xFFFFFF), buttonLine: hex(0xCFD2D2),
                         recentFill: hex(0xDCEDEE), recentEdge: hex(0x00727B), recentInk: hex(0x00727B), dark: false)
    static let dark = P(bg: hex(0x1E1E1E), bar: hex(0x262626), surface: hex(0x262626), high: hex(0x333333), text: hex(0xE5E5E5),
                        secondary: hex(0xA8A8A8), line: hex(0x4A4A4A), accent: hex(0x43B59E), onAccent: hex(0x00382F),
                        button: hex(0x333333), buttonLine: hex(0x4F4F4F),
                        recentFill: hex(0x0B2A2D), recentEdge: hex(0x00727B), recentInk: hex(0x5CC3CB), dark: true)
}

struct Supercircle: Shape {
    var exponent: Double = 4
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let a = rect.width / 2, b = rect.height / 2
        for i in 0...120 {
            let t = Double(i) / 120 * 2 * .pi
            let c = cos(t), s = sin(t)
            let x = a * CGFloat(copysign(pow(abs(c), 2 / exponent), c))
            let y = b * CGFloat(copysign(pow(abs(s), 2 / exponent), s))
            let pt = CGPoint(x: rect.midX + x, y: rect.midY + y)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }
}

struct Badge: View {
    let letter: String; let size: CGFloat; let p: P
    var body: some View {
        ZStack {
            Supercircle().fill(p.accent)
            Text(letter).font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(p.onAccent)
        }.frame(width: size, height: size)
    }
}

struct ChooseButton: View {
    let p: P
    var body: some View {
        Text("Scegli…").font(.system(size: 11, weight: .medium)).foregroundStyle(p.text)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 7).fill(p.button))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(p.buttonLine))
    }
}

/// The window frame shared by every variant: title bar, path bar, recent row, content.
struct Frame<Content: View>: View {
    let p: P
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(p.dark ? hex(0x4A4A4A) : hex(0xD6D4CF)).frame(width: 9, height: 9) }
                Text("Nuovo confronto").font(.system(size: 10, weight: .semibold)).foregroundStyle(p.text).padding(.leading, 8)
                Spacer()
            }
            .padding(.horizontal, 10).frame(height: 30).background(p.bg)
            HStack {
                Badge(letter: "A", size: 12, p: p)
                Text("Trascina un file o una cartella").font(.system(size: 8.5)).foregroundStyle(p.secondary)
                Spacer()
                Badge(letter: "B", size: 12, p: p)
                Text("Trascina un file o una cartella").font(.system(size: 8.5)).foregroundStyle(p.secondary)
                Spacer()
            }
            .padding(.horizontal, 8).frame(height: 20).background(p.bar)
            VStack(alignment: .leading, spacing: 4) {
                Text("Confronti recenti").font(.system(size: 8.5, weight: .semibold)).foregroundStyle(p.secondary)
                HStack {
                    Image(systemName: "doc.on.doc").font(.system(size: 10)).foregroundStyle(p.recentInk).padding(.leading, 14)
                    Spacer()
                    Text("01.txt").font(.system(size: 9, weight: .semibold)).foregroundStyle(p.text)
                    Image(systemName: "arrow.left.arrow.right").font(.system(size: 8, weight: .bold)).foregroundStyle(p.recentInk)
                    Text("02.txt").font(.system(size: 9, weight: .semibold)).foregroundStyle(p.text)
                    Spacer()
                    Text("1 ora fa").font(.system(size: 8)).foregroundStyle(p.secondary).padding(.trailing, 10)
                }
                .frame(height: 26)
                .background(HStack(spacing: 0) { p.recentEdge.frame(width: 2.5); p.recentFill }.clipShape(RoundedRectangle(cornerRadius: 6)))
                content().frame(maxWidth: .infinity, maxHeight: .infinity).padding(.top, 8)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(p.bg)
            p.bar.frame(height: 16)
        }
        .frame(width: 520, height: 330)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(p.dark ? hex(0x3A3A3A) : hex(0xD6D4CF)))
    }
}

struct DropText: View {
    let p: P; var compact = false
    var body: some View {
        VStack(spacing: 5) {
            Text("Trascina qui un file o una cartella").font(.system(size: compact ? 9.5 : 10.5, weight: .semibold)).foregroundStyle(p.text)
            if !compact {
                Text("Oppure trascina due file insieme").font(.system(size: 8.5)).foregroundStyle(p.secondary)
            }
        }
    }
}

struct Variant: View {
    let n: Int; let p: P
    var body: some View {
        switch n {
        case 1: // Two squircles, dashed, in place of the rectangles.
            HStack(spacing: 14) {
                ForEach(["A", "B"], id: \.self) { l in
                    VStack(spacing: 8) { Badge(letter: l, size: 26, p: p); DropText(p: p); ChooseButton(p: p) }
                        .frame(width: 190, height: 190)
                        .background(Supercircle(exponent: 5).strokeBorderLike(p.line, dash: true))
                }
            }
        case 2: // One card split in two, the swap in the middle.
            ZStack {
                HStack(spacing: 0) {
                    ForEach(["A", "B"], id: \.self) { l in
                        VStack(spacing: 8) { Badge(letter: l, size: 26, p: p); DropText(p: p); ChooseButton(p: p) }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if l == "A" { p.line.frame(width: 1).padding(.vertical, 24) }
                    }
                }
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(p.surface))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.line.opacity(0.6)))
                .shadow(color: .black.opacity(p.dark ? 0 : 0.05), radius: 8, y: 2)
                ZStack {
                    Circle().fill(p.bg)
                    Circle().strokeBorder(p.line)
                    Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(p.accent)
                }
                .frame(width: 28, height: 28)
            }
        case 3: // Two soft filled cards, no dashes, the letter as a large watermark.
            HStack(spacing: 14) {
                ForEach(["A", "B"], id: \.self) { l in
                    ZStack {
                        Text(l).font(.system(size: 120, weight: .heavy)).foregroundStyle(p.accent.opacity(p.dark ? 0.12 : 0.10))
                        VStack(spacing: 8) { DropText(p: p); ChooseButton(p: p) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(p.surface))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.line.opacity(0.5)))
                }
            }
        case 5, 6, 7: // Rectangular supercircles that fill the space: dashed, tinted, or both.
            let exponent: Double = n == 5 ? 4 : (n == 6 ? 6 : 10)
            HStack(spacing: 14) {
                ForEach(["A", "B"], id: \.self) { l in
                    VStack(spacing: 8) { Badge(letter: l, size: 26, p: p); DropText(p: p); ChooseButton(p: p) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            ZStack {
                                if n != 5 { Supercircle(exponent: exponent).fill(p.accent.opacity(p.dark ? 0.08 : 0.06)) }
                                Supercircle(exponent: exponent)
                                    .stroke(n == 6 ? p.accent.opacity(0.55) : p.line, style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
                            }
                        }
                }
            }
        default: // Minimal: two small squircle slots joined by a dashed bridge, like the icon.
            VStack(spacing: 12) {
                Spacer()
                HStack(spacing: 0) {
                    slot("A")
                    Path { path in path.move(to: CGPoint(x: 0, y: 1)); path.addLine(to: CGPoint(x: 90, y: 1)) }
                        .stroke(p.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                        .frame(width: 90, height: 2)
                    slot("B")
                }
                Text("Trascina due file o due cartelle sui riquadri, o sull'icona nel Dock")
                    .font(.system(size: 9)).foregroundStyle(p.secondary)
                Spacer()
            }
        }
    }

    func slot(_ l: String) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Supercircle().fill(p.surface)
                Supercircle().stroke(p.line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                Text(l).font(.system(size: 34, weight: .bold)).foregroundStyle(p.accent)
            }
            .frame(width: 96, height: 96)
            ChooseButton(p: p)
        }
    }
}

extension Shape {
    func strokeBorderLike(_ color: Color, dash: Bool) -> some View {
        self.stroke(color, style: StrokeStyle(lineWidth: 1.6, dash: dash ? [6, 4] : []))
    }
}

struct LayoutSheet: View {
    let titles = ["1. Due supercerchi tratteggiati al posto dei rettangoli",
                  "2. Una scheda unica divisa in due, con lo scambio al centro",
                  "3. Due schede piene senza tratteggio, con la lettera in filigrana",
                  "4. Essenziale: due riquadri piccoli uniti da un ponte, come l'icona"]
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Difform · schermata iniziale: proposte").font(.system(size: 17, weight: .bold))
            ForEach(0..<4, id: \.self) { i in
                VStack(alignment: .leading, spacing: 8) {
                    Text(titles[i]).font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 20) {
                        Frame(p: .light) { Variant(n: i + 1, p: .light) }
                        Frame(p: .dark) { Variant(n: i + 1, p: .dark) }
                    }
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(28)
        .background(hex(0xEEEDEA))
    }
}

/// Colors for the recent row: (name, light fill, light edge/ink, dark fill, dark edge, dark ink).
let recentOptions: [(String, String, UInt32, UInt32, UInt32, UInt32, UInt32)] = [
    ("Roccobot", "#00727B (deciso)", 0xDCEDEE, 0x00727B, 0x0B2A2D, 0x00727B, 0x5CC3CB),
    ("Classico", "Ardesia-01 · blu ardesia", 0xE2EAF4, 0x3E6A9E, 0x172231, 0x4F7FB8, 0x8DB4E2),
    ("Classico", "Ardesia-02 · indaco tenue", 0xE6E6F5, 0x5257A6, 0x1C1D33, 0x6469C0, 0xA4A8EC),
    ("Classico", "Ardesia-03 · grigio perla", 0xE9EAEC, 0x5D6470, 0x24262A, 0x737B88, 0xB4BAC4),
    ("Brezza", "Brezza-01 · salvia", 0xE4EEE4, 0x4F7D57, 0x18261A, 0x5E9468, 0x9CCBA4),
    ("Brezza", "Brezza-02 · rosa antico", 0xF4E4E8, 0x9A4E62, 0x2E1A1F, 0xB0607A, 0xE3A2B4),
    ("Brezza", "Brezza-03 · lavanda", 0xEDE6F4, 0x6F55A0, 0x241D30, 0x8268B8, 0xC1AEE6),
]

struct RecentSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Difform · colori dei confronti recenti per tavolozza").font(.system(size: 17, weight: .bold))
            ForEach(0..<recentOptions.count, id: \.self) { i in
                let o = recentOptions[i]
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(o.0).font(.system(size: 12, weight: .bold))
                        Text(o.1).font(.system(size: 11)).foregroundStyle(hex(0x5B6360))
                    }
                    .frame(width: 190, alignment: .leading)
                    row(fill: hex(o.2), edge: hex(o.3), ink: hex(o.3), bg: hex(0xFCFBF8), text: hex(0x1A1C1B), secondary: hex(0x5B6360))
                    row(fill: hex(o.4), edge: hex(o.5), ink: hex(o.6), bg: hex(0x1E1E1E), text: hex(0xE5E5E5), secondary: hex(0xA8A8A8))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(28)
        .background(hex(0xEEEDEA))
    }

    func row(fill: Color, edge: Color, ink: Color, bg: Color, text: Color, secondary: Color) -> some View {
        HStack {
            Image(systemName: "doc.on.doc").font(.system(size: 13)).foregroundStyle(ink).padding(.leading, 16)
            Spacer()
            Text("01.txt").font(.system(size: 12, weight: .semibold)).foregroundStyle(text)
            Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(ink)
            Text("02.txt").font(.system(size: 12, weight: .semibold)).foregroundStyle(text)
            Spacer()
            Text("1 ora fa").font(.system(size: 10)).foregroundStyle(secondary).padding(.trailing, 12)
        }
        .frame(width: 400, height: 38)
        .background(HStack(spacing: 0) { edge.frame(width: 3); fill }.clipShape(RoundedRectangle(cornerRadius: 8)))
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(bg))
    }
}

@MainActor func write<V: View>(_ view: V, to path: String) {
    let r = ImageRenderer(content: view)
    r.scale = 2
    guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { fatalError("render failed") }
    try! png.write(to: URL(fileURLWithPath: path))
}

struct SuperSheet: View {
    let titles = ["5. Supercerchi rettangolari a tutto spazio, tratteggiati (esponente 4, angoli morbidi)",
                  "6. Stessa forma più squadrata (esponente 6), velo e tratteggio color accento",
                  "7. Quasi rettangoli (esponente 10), velo leggero e tratteggio neutro"]
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Difform · schermata iniziale: supercerchi rettangolari").font(.system(size: 17, weight: .bold))
            ForEach(0..<3, id: \.self) { i in
                VStack(alignment: .leading, spacing: 8) {
                    Text(titles[i]).font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 20) {
                        Frame(p: .light) { Variant(n: i + 5, p: .light) }
                        Frame(p: .dark) { Variant(n: i + 5, p: .dark) }
                    }
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(28)
        .background(hex(0xEEEDEA))
    }
}

/// The A and B badges in the recent row's color of each palette: (name, light fill, light
/// edge, dark fill, dark edge, dark ink).
let badgeOptions: [(String, UInt32, UInt32, UInt32, UInt32, UInt32)] = [
    ("Roccobot", 0xDCEDEE, 0x00727B, 0x15373A, 0x12939C, 0x5CC3CB),
    ("Classico · indaco tenue", 0xE6E6F5, 0x5257A6, 0x33354F, 0x6469C0, 0xA4A8EC),
    ("Brezza · salvia", 0xE4EEE4, 0x4F7D57, 0x314134, 0x5E9468, 0x9CCBA4),
]

struct TintBadge: View {
    let letter: String; let size: CGFloat; let fill: Color; let ink: Color
    var body: some View {
        ZStack {
            Supercircle().fill(fill)
            Text(letter).font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(ink)
        }.frame(width: size, height: size)
    }
}

struct BadgeSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Difform · badge A e B nel colore dei recenti").font(.system(size: 17, weight: .bold))
            ForEach(0..<badgeOptions.count, id: \.self) { i in
                let o = badgeOptions[i]
                HStack(spacing: 16) {
                    Text(o.0).font(.system(size: 12, weight: .bold)).frame(width: 160, alignment: .leading)
                    sample(bg: hex(0xFCFBF8), bar: hex(0xF3F1EE), fill: hex(o.1), edge: hex(o.2), ink: hex(o.2),
                           badge: hex(o.2), letter: hex(0xFCFBF8), text: hex(0x1A1C1B), secondary: hex(0x5B6360))
                    sample(bg: hex(0x1E1E1E), bar: hex(0x262626), fill: hex(o.3), edge: hex(o.4), ink: hex(o.5),
                           badge: hex(o.4), letter: hex(0x1E1E1E), text: hex(0xE5E5E5), secondary: hex(0xA8A8A8))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(28)
        .background(hex(0xEEEDEA))
    }

    func sample(bg: Color, bar: Color, fill: Color, edge: Color, ink: Color, badge: Color, letter: Color, text: Color, secondary: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                TintBadge(letter: "A", size: 16, fill: badge, ink: letter)
                Text("documento-v1.txt").font(.system(size: 10)).foregroundStyle(text)
                Spacer()
                TintBadge(letter: "B", size: 16, fill: badge, ink: letter)
                Text("documento-v2.txt").font(.system(size: 10)).foregroundStyle(text)
                Spacer()
            }
            .padding(.horizontal, 8).frame(height: 26).background(RoundedRectangle(cornerRadius: 6).fill(bar))
            HStack {
                Image(systemName: "doc.on.doc").font(.system(size: 12)).foregroundStyle(ink).padding(.leading, 14)
                Spacer()
                Text("01.txt").font(.system(size: 11, weight: .semibold)).foregroundStyle(text)
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 9, weight: .bold)).foregroundStyle(ink)
                Text("02.txt").font(.system(size: 11, weight: .semibold)).foregroundStyle(text)
                Spacer()
                Text("1 ora fa").font(.system(size: 9)).foregroundStyle(secondary).padding(.trailing, 10)
            }
            .frame(height: 32)
            .background(HStack(spacing: 0) { edge.frame(width: 3); fill }.clipShape(RoundedRectangle(cornerRadius: 7)))
            HStack(spacing: 40) {
                ForEach(["A", "B"], id: \.self) { l in
                    VStack(spacing: 6) {
                        TintBadge(letter: l, size: 36, fill: badge, ink: letter)
                        Text("Trascina qui un file o una cartella").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(text)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .padding(12)
        .frame(width: 420)
        .background(RoundedRectangle(cornerRadius: 12).fill(bg))
    }
}

MainActor.assumeIsolated {
    if CommandLine.arguments.count > 4 { write(BadgeSheet(), to: CommandLine.arguments[4]) }
    if CommandLine.arguments.count > 3 { write(SuperSheet(), to: CommandLine.arguments[3]) }
    write(LayoutSheet(), to: CommandLine.arguments[1])
    write(RecentSheet(), to: CommandLine.arguments[2])
}
