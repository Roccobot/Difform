// Draws a mockup of four looks for the recent pairs on the start screen, in both themes.
// Usage: swift Tools/RecentPairsMockup.swift out.png
import AppKit
import SwiftUI

struct Palette {
    var bg, surface, high, text, secondary, line, accent, onAccent, accentText, accentSoft: Color
    static func hex(_ v: UInt32) -> Color { Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255) }
    static let light = Palette(bg: hex(0xFCFBF8), surface: hex(0xFFFEFC), high: hex(0xEDECE8), text: hex(0x1A1C1B), secondary: hex(0x5B6360),
                               line: hex(0xDAD9D5), accent: hex(0x43B59E), onAccent: hex(0x00382F), accentText: hex(0x0B6B5B), accentSoft: hex(0xEBFFF7))
    static let dark = Palette(bg: hex(0x151B1A), surface: hex(0x1E2523), high: hex(0x333B39), text: hex(0xE4E9E7), secondary: hex(0xA9B3B0),
                              line: hex(0x3C4442), accent: hex(0x43B59E), onAccent: hex(0x00382F), accentText: hex(0x4FD9BE), accentSoft: hex(0x004247))
}

let pairs = [("01.txt", "02.txt", "Documenti", "2 ore fa"),
             ("relazione-trimestrale-europa-rivista.txt", "relazione-trimestrale-europa-approvata.txt", "Lavoro/Report", "ieri")]

struct Variant: View {
    let n: Int
    let p: Palette
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<pairs.count, id: \.self) { i in row(pairs[i]) }
        }
    }

    func name(_ s: String) -> some View { Text(s).lineLimit(1).truncationMode(.middle) }

    @ViewBuilder func row(_ pair: (String, String, String, String)) -> some View {
        switch n {
        case 1: // Current: filled pills in one card.
            HStack(spacing: 12) {
                name(pair.0).font(.system(size: 12, weight: .medium)).foregroundStyle(p.onAccent)
                    .padding(.horizontal, 10).padding(.vertical, 3).background(Capsule().fill(p.accent)).frame(maxWidth: .infinity)
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(p.accentText)
                name(pair.1).font(.system(size: 12, weight: .medium)).foregroundStyle(p.onAccent)
                    .padding(.horizontal, 10).padding(.vertical, 3).background(Capsule().fill(p.accent)).frame(maxWidth: .infinity)
            }
            .padding(8).background(RoundedRectangle(cornerRadius: 10).fill(p.surface))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(p.line))
        case 2: // Outlined pills: lighter, the accent only draws the edge.
            HStack(spacing: 10) {
                name(pair.0).font(.system(size: 12, weight: .medium)).foregroundStyle(p.accentText)
                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(Capsule().strokeBorder(p.accent, lineWidth: 1.2)).frame(maxWidth: .infinity)
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(p.secondary)
                name(pair.1).font(.system(size: 12, weight: .medium)).foregroundStyle(p.accentText)
                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(Capsule().strokeBorder(p.accent, lineWidth: 1.2)).frame(maxWidth: .infinity)
            }
            .padding(8).background(RoundedRectangle(cornerRadius: 10).fill(p.surface))
        case 3: // One joined capsule: A | B in a single shape, like a segmented control.
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text("A").font(.system(size: 10, weight: .bold)).foregroundStyle(p.accent)
                        .frame(width: 16, height: 16).background(RoundedRectangle(cornerRadius: 4).fill(p.onAccent))
                    name(pair.0).font(.system(size: 12, weight: .medium)).foregroundStyle(p.onAccent)
                }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 28)
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 11, weight: .bold)).foregroundStyle(p.onAccent)
                    .frame(width: 30, height: 28).background(p.accent.opacity(0.75))
                HStack(spacing: 6) {
                    Text("B").font(.system(size: 10, weight: .bold)).foregroundStyle(p.accent)
                        .frame(width: 16, height: 16).background(RoundedRectangle(cornerRadius: 4).fill(p.onAccent))
                    name(pair.1).font(.system(size: 12, weight: .medium)).foregroundStyle(p.onAccent)
                }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 28)
            }
            .background(p.accent).clipShape(RoundedRectangle(cornerRadius: 14))
        default: // A list row: document icons, names in plain text, folder and time below.
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "doc.on.doc").font(.system(size: 18)).foregroundStyle(p.accentText).frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        name(pair.0).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.text)
                        Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(p.accentText)
                        name(pair.1).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.text)
                    }
                    Text("\(pair.2) · \(pair.3)").font(.system(size: 11)).foregroundStyle(p.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(p.secondary)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(p.accentSoft.opacity(0.6)))
            .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 2).fill(p.accent).frame(width: 3).padding(.vertical, 6) }
        }
    }
}

let titles = ["1 · Attuale: pillole piene in una scheda", "2 · Pillole a contorno, più leggere",
              "3 · Una capsula unica A ⇄ B", "4 · Riga d'elenco, con cartella e data"]

struct Sheet: View {
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            column(Palette.light, "Tema chiaro")
            column(Palette.dark, "Tema scuro")
        }
        .frame(width: 1400)
    }
    func column(_ p: Palette, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(p.text)
            ForEach(0..<4, id: \.self) { i in
                VStack(alignment: .leading, spacing: 8) {
                    Text(titles[i]).font(.system(size: 12, weight: .semibold)).foregroundStyle(p.secondary)
                    Variant(n: i + 1, p: p)
                }
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(p.bg)
    }
}

@MainActor func render() {
    let r = ImageRenderer(content: Sheet())
    r.scale = 2
    guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { fatalError("render failed") }
    try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
MainActor.assumeIsolated { render() }
