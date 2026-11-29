// Mockup of four icon concepts in a Liquid Glass style (translucent layers over a colored
// tile, light from the top left). Usage: swift Tools/IconGlassMockup.swift out.png
import AppKit
import SwiftUI

func hex(_ v: UInt32, _ a: Double = 1) -> Color {
    Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255, opacity: a)
}

/// A shape made of glass: a translucent fill, a bright rim on the lit edge and a soft shadow.
struct Glass<S: Shape>: View {
    let shape: S
    var tint: Color = .white
    var strength: Double = 0.30
    var body: some View {
        shape.fill(LinearGradient(colors: [tint.opacity(strength + 0.18), tint.opacity(strength - 0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.15), .white.opacity(0.45)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.2))
            .shadow(color: .black.opacity(0.22), radius: 8, y: 5)
    }
}

/// The tile macOS 27 masks every app icon to, with the background gradient.
struct Tile<Content: View>: View {
    let colors: [Color]
    @ViewBuilder let content: () -> Content
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(RadialGradient(colors: [.white.opacity(0.28), .clear], center: .topLeading, startRadius: 0, endRadius: 220))
            content()
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
        }
        .frame(width: 256, height: 256)
    }
}

let teal = [hex(0x00727B), hex(0x43B59E), hex(0x4FD9BE)]
let blue = hex(0x5CA0E7), red = hex(0xE47C79), green = hex(0x53C665)

/// 1 · Two glass sheets, the front one with colored change lines.
struct ConceptSheets: View {
    var body: some View {
        Tile(colors: teal) {
            ZStack {
                Glass(shape: RoundedRectangle(cornerRadius: 18, style: .continuous)).frame(width: 104, height: 150).offset(x: -30, y: -10)
                Glass(shape: RoundedRectangle(cornerRadius: 18, style: .continuous), strength: 0.42).frame(width: 104, height: 150).offset(x: 30, y: 12)
                VStack(alignment: .leading, spacing: 11) {
                    Capsule().fill(.white.opacity(0.85)).frame(width: 60, height: 8)
                    Capsule().fill(blue).frame(width: 70, height: 8)
                    Capsule().fill(.white.opacity(0.85)).frame(width: 50, height: 8)
                    Capsule().fill(green).frame(width: 64, height: 8)
                    Capsule().fill(.white.opacity(0.85)).frame(width: 40, height: 8)
                }
                .offset(x: 30, y: 12)
            }
        }
    }
}

/// 2 · Lines of text split down the middle: the changed ones step out of line.
struct ConceptBars: View {
    var body: some View {
        Tile(colors: teal) {
            VStack(spacing: 12) {
                ForEach(0..<5, id: \.self) { i in
                    HStack(spacing: 10) {
                        Glass(shape: Capsule(), tint: i == 1 ? blue : (i == 3 ? red : .white), strength: i == 1 || i == 3 ? 0.75 : 0.32)
                            .frame(width: [70, 58, 74, 50, 64][i], height: 18)
                        Glass(shape: Capsule(), tint: i == 1 ? blue : (i == 3 ? green : .white), strength: i == 1 || i == 3 ? 0.75 : 0.32)
                            .frame(width: [70, 76, 74, 66, 64][i], height: 18)
                            .offset(x: i == 3 ? 8 : 0)
                    }
                    .frame(width: 170, alignment: .leading)
                }
            }
        }
    }
}

/// 3 · A rounded "D" cut in two halves that don't quite line up.
struct ConceptMonogram: View {
    struct Half: Shape {
        let left: Bool
        func path(in r: CGRect) -> Path {
            var p = Path()
            if left {
                p.addRoundedRect(in: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height), cornerSize: CGSize(width: 14, height: 14))
            } else {
                p.move(to: CGPoint(x: r.minX, y: r.minY))
                p.addArc(center: CGPoint(x: r.minX, y: r.midY), radius: r.height / 2, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                p.closeSubpath()
            }
            return p
        }
    }
    var body: some View {
        Tile(colors: teal) {
            HStack(spacing: 8) {
                Glass(shape: Half(left: true), strength: 0.40).frame(width: 46, height: 150)
                Glass(shape: Half(left: false), tint: hex(0xEBFFF7), strength: 0.55).frame(width: 75, height: 150).offset(y: 14)
            }
            .offset(x: -14)
        }
    }
}

/// 4 · Two columns joined by a glass bridge where they differ.
struct ConceptBridge: View {
    var body: some View {
        Tile(colors: teal) {
            ZStack {
                HStack(spacing: 44) {
                    Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous)).frame(width: 64, height: 156)
                    Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous)).frame(width: 64, height: 156)
                }
                Path { p in
                    p.move(to: CGPoint(x: 96, y: 108))
                    p.addCurve(to: CGPoint(x: 160, y: 146), control1: CGPoint(x: 128, y: 108), control2: CGPoint(x: 128, y: 146))
                }
                .stroke(LinearGradient(colors: [.white, hex(0xEBFFF7)], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
                .frame(width: 256, height: 256)
                Capsule().fill(blue).frame(width: 40, height: 9).offset(x: -54, y: -20)
                Capsule().fill(blue).frame(width: 40, height: 9).offset(x: 54, y: 18)
            }
        }
    }
}

struct Sheet: View {
    let concepts: [(String, AnyView)] = [
        ("1 · Due fogli di vetro", AnyView(ConceptSheets())),
        ("2 · Righe divise a metà", AnyView(ConceptBars())),
        ("3 · Monogramma D in due metà", AnyView(ConceptMonogram())),
        ("4 · Due colonne e un ponte", AnyView(ConceptBridge())),
    ]
    var body: some View {
        VStack(spacing: 0) {
            ForEach([false, true], id: \.self) { dark in
                HStack(alignment: .top, spacing: 40) {
                    ForEach(0..<concepts.count, id: \.self) { i in
                        VStack(spacing: 14) {
                            concepts[i].1
                            HStack(spacing: 14) {
                                concepts[i].1.scaleEffect(0.25).frame(width: 64, height: 64)
                                concepts[i].1.scaleEffect(0.125).frame(width: 32, height: 32)
                            }
                            Text(concepts[i].0).font(.system(size: 14, weight: .semibold)).foregroundStyle(dark ? hex(0xE4E9E7) : hex(0x1A1C1B))
                        }
                    }
                }
                .padding(40)
                .frame(maxWidth: .infinity)
                .background(dark ? hex(0x151B1A) : hex(0xFCFBF8))
            }
        }
        .frame(width: 1320)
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
