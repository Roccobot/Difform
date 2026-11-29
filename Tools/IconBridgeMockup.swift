// Mockup of the chosen icon (two columns and a bridge) in its standard (light) and dark
// variants. The base teal is #00727B made darker and greyer; the two short lines at the ends
// of the bridge stay #43B59E in both variants. Usage: swift Tools/IconBridgeMockup.swift out.png
import AppKit
import SwiftUI

func hex(_ v: UInt32, _ a: Double = 1) -> Color {
    Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255, opacity: a)
}

let mark = hex(0x43B59E)   // the only color shared by both variants

struct Variant {
    var name: String
    var tile: [Color]
    var glass: Color
    var glassStrength: Double
    var bridge: [Color]
    var page: Color
    var label: Color
}

let standard = Variant(name: "Standard (chiara)", tile: [hex(0x2E7F83), hex(0x1C676C), hex(0x14555A)],
                       glass: .white, glassStrength: 0.30, bridge: [.white, hex(0xEFF7F5)], page: hex(0xFCFBF8), label: hex(0x1A1C1B))
let dark = Variant(name: "Scura", tile: [hex(0x25302F), hex(0x161E1D), hex(0x0E1413)],
                   glass: hex(0xB9D9D2), glassStrength: 0.16, bridge: [hex(0xDCEDEA), hex(0xB9D9D2)], page: hex(0x151B1A), label: hex(0xE4E9E7))

struct Glass<S: Shape>: View {
    let shape: S
    let tint: Color
    let strength: Double
    var body: some View {
        shape.fill(LinearGradient(colors: [tint.opacity(strength + 0.16), tint.opacity(max(0.04, strength - 0.10))],
                                  startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.12), .white.opacity(0.4)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 5)
    }
}

struct Icon: View {
    let v: Variant
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(LinearGradient(colors: v.tile, startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .fill(RadialGradient(colors: [.white.opacity(0.18), .clear], center: .topLeading, startRadius: 0, endRadius: 230))
            HStack(spacing: 44) {
                Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: v.glass, strength: v.glassStrength).frame(width: 64, height: 156)
                Glass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: v.glass, strength: v.glassStrength).frame(width: 64, height: 156)
            }
            Path { p in
                p.move(to: CGPoint(x: 100, y: 108))
                p.addCurve(to: CGPoint(x: 156, y: 146), control1: CGPoint(x: 128, y: 108), control2: CGPoint(x: 128, y: 146))
            }
            .stroke(LinearGradient(colors: v.bridge, startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 13, lineCap: .round))
            .shadow(color: .black.opacity(0.22), radius: 4, y: 3)
            .frame(width: 256, height: 256)
            Capsule().fill(mark).frame(width: 40, height: 10).offset(x: -54, y: -20)
            Capsule().fill(mark).frame(width: 40, height: 10).offset(x: 54, y: 18)
            RoundedRectangle(cornerRadius: 58, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
        }
        .frame(width: 256, height: 256)
    }
}

struct Sheet: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach([standard, dark], id: \.name) { v in
                VStack(spacing: 18) {
                    Icon(v: v)
                    HStack(spacing: 18) {
                        Icon(v: v).scaleEffect(0.5).frame(width: 128, height: 128)
                        Icon(v: v).scaleEffect(0.25).frame(width: 64, height: 64)
                        Icon(v: v).scaleEffect(0.125).frame(width: 32, height: 32)
                        Icon(v: v).scaleEffect(0.0625).frame(width: 16, height: 16)
                    }
                    Text(v.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(v.label)
                    Text("Lineette del ponte: #43B59E").font(.system(size: 12)).foregroundStyle(v.label.opacity(0.7))
                }
                .padding(44)
                .frame(maxWidth: .infinity)
                .background(v.page)
            }
        }
        .frame(width: 1100)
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
