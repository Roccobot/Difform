// Color tests for the two "bridge" icon concepts: the vertical one (two columns) and the
// horizontal one (two bars that read as ≠). The bridge and its two end lines are drawn as one
// continuous stroke. Usage: swift Tools/IconBridgeVariants.swift out.png
import AppKit
import SwiftUI

func hex(_ v: UInt32, _ a: Double = 1) -> Color {
    Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255, opacity: a)
}

struct Combo {
    var name: String
    var tile: [Color]
    var glass: Color
    var glassStrength: Double
    var line: [Color]
}

let combos: [Combo] = [
    Combo(name: "A · petrolio + corallo", tile: [hex(0x2E7F83), hex(0x1C676C), hex(0x14555A)], glass: .white, glassStrength: 0.28, line: [hex(0xFF8F6B), hex(0xFF6F61)]),
    Combo(name: "B · petrolio + ambra", tile: [hex(0x2E7F83), hex(0x1C676C), hex(0x14555A)], glass: .white, glassStrength: 0.28, line: [hex(0xFFD166), hex(0xFFB020)]),
    Combo(name: "C · petrolio + bianco", tile: [hex(0x2E7F83), hex(0x1C676C), hex(0x14555A)], glass: .white, glassStrength: 0.24, line: [.white, hex(0xDFF7F1)]),
    Combo(name: "D · menta chiara + petrolio", tile: [hex(0xF2FBF8), hex(0xD7EFE8), hex(0xBFE3D9)], glass: hex(0x0B6B5B), glassStrength: 0.12, line: [hex(0x0B6B5B), hex(0x00727B)]),
    Combo(name: "E · blu notte + lime", tile: [hex(0x24505C), hex(0x183B45), hex(0x102C34)], glass: .white, glassStrength: 0.22, line: [hex(0xC7EE6B), hex(0x9BD34A)]),
    Combo(name: "F · scura + #43B59E", tile: [hex(0x25302F), hex(0x161E1D), hex(0x0E1413)], glass: hex(0xB9D9D2), glassStrength: 0.16, line: [hex(0x5FD4BC), hex(0x43B59E)]),
]

struct Glass<S: Shape>: View {
    let shape: S
    let tint: Color
    let strength: Double
    var body: some View {
        shape.fill(LinearGradient(colors: [tint.opacity(strength + 0.16), tint.opacity(max(0.04, strength - 0.10))],
                                  startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.12), .white.opacity(0.4)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2))
            .shadow(color: .black.opacity(0.22), radius: 8, y: 5)
    }
}

/// One stroke: the line in the first panel, the bridge, the line in the second panel.
struct Bridge: Shape {
    let horizontal: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        if horizontal {
            // From the left end of the lower bar, up across, to the right end of the upper bar: ≠.
            p.move(to: CGPoint(x: 62, y: 158))
            p.addLine(to: CGPoint(x: 100, y: 158))
            p.addCurve(to: CGPoint(x: 156, y: 98), control1: CGPoint(x: 132, y: 158), control2: CGPoint(x: 124, y: 98))
            p.addLine(to: CGPoint(x: 194, y: 98))
        } else {
            p.move(to: CGPoint(x: 62, y: 108))
            p.addLine(to: CGPoint(x: 100, y: 108))
            p.addCurve(to: CGPoint(x: 156, y: 148), control1: CGPoint(x: 130, y: 108), control2: CGPoint(x: 126, y: 148))
            p.addLine(to: CGPoint(x: 194, y: 148))
        }
        return p
    }
}

struct Icon: View {
    let c: Combo
    let horizontal: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(LinearGradient(colors: c.tile, startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(RadialGradient(colors: [.white.opacity(0.18), .clear], center: .topLeading, startRadius: 0, endRadius: 230))
            if horizontal {
                VStack(spacing: 22) {
                    Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: c.glass, strength: c.glassStrength).frame(width: 166, height: 58)
                    Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: c.glass, strength: c.glassStrength).frame(width: 166, height: 58)
                }
            } else {
                HStack(spacing: 44) {
                    Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: c.glass, strength: c.glassStrength).frame(width: 64, height: 156)
                    Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: c.glass, strength: c.glassStrength).frame(width: 64, height: 156)
                }
            }
            Bridge(horizontal: horizontal)
                .stroke(LinearGradient(colors: c.line, startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
                .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
                .frame(width: 256, height: 256)
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
        }
        .frame(width: 256, height: 256)
    }
}

struct Sheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach([false, true], id: \.self) { horizontal in
                VStack(alignment: .leading, spacing: 14) {
                    Text(horizontal ? "Nuovo concept: due barre orizzontali, il ponte forma ≠" : "Concept 4: due colonne e un ponte")
                        .font(.system(size: 17, weight: .bold)).foregroundStyle(hex(0x1A1C1B))
                    HStack(alignment: .top, spacing: 22) {
                        ForEach(0..<combos.count, id: \.self) { i in
                            VStack(spacing: 10) {
                                Icon(c: combos[i], horizontal: horizontal).scaleEffect(0.62).frame(width: 160, height: 160)
                                HStack(spacing: 8) {
                                    Icon(c: combos[i], horizontal: horizontal).scaleEffect(0.25).frame(width: 64, height: 64)
                                    Icon(c: combos[i], horizontal: horizontal).scaleEffect(0.125).frame(width: 32, height: 32)
                                }
                                Text(combos[i].name).font(.system(size: 11, weight: .semibold)).foregroundStyle(i == combos.count - 1 ? hex(0xE4E9E7) : hex(0x1A1C1B))
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(i == combos.count - 1 ? hex(0x151B1A) : hex(0xFFFEFC)))
                            .environment(\.colorScheme, i == combos.count - 1 ? .dark : .light)
                        }
                    }
                }
                .padding(28)
            }
        }
        .background(hex(0xEDECE8))
        .frame(width: 1260)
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
