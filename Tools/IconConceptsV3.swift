// Draws icon concepts: the bridge as one continuous line split in colored parts (white inside
// the panels, dark petrol across), plus new directions. Each on the light and the dark Dock.
// Usage: swift Tools/IconConceptsV3.swift out.png [d|d2|ne|ne2|ne3|ne3-icon|ne4|harmonic]   (d: the D-shaped rows; d2: objects shaped like a D; ne, ne2: ≠ becoming a D)
import AppKit
import SwiftUI

func hex(_ v: UInt32, _ a: Double = 1) -> Color {
    Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255, opacity: a)
}

struct Squircle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let a = r.width / 2, b = r.height / 2
        for i in 0...360 {
            let t = Double(i) / 360 * 2 * .pi
            let c = cos(t), s = sin(t)
            let pt = CGPoint(x: r.midX + a * CGFloat(copysign(pow(abs(c), 0.4), c)), y: r.midY + b * CGFloat(copysign(pow(abs(s), 0.4), s)))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// The icon plate: a squircle with a soft top light.
struct Plate<Content: View>: View {
    var top: UInt32 = 0x4E8B8E, bottom: UInt32 = 0x2C5A5E
    @ViewBuilder let content: (CGFloat) -> Content
    var body: some View {
        GeometryReader { g in
            let s = g.size.width
            ZStack {
                Squircle().fill(LinearGradient(colors: [hex(top), hex(bottom)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Squircle().strokeBorderLike(hex(0xFFFFFF, 0.25), width: s * 0.006)
                content(s)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        // One shadow for the whole icon: without the group each stroke cast its own shadow on
        // the others, and the joins looked grey.
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: 10, y: 6)
    }
}

extension Shape {
    func strokeBorderLike(_ c: Color, width: CGFloat) -> some View { self.stroke(c, lineWidth: width) }
}

/// A frosted glass panel.
struct Panel: View {
    let rect: CGRect
    var body: some View {
        RoundedRectangle(cornerRadius: rect.width * 0.14, style: .continuous)
            .fill(LinearGradient(colors: [hex(0xFFFFFF, 0.32), hex(0xFFFFFF, 0.16)], startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: rect.width * 0.14, style: .continuous).stroke(hex(0xFFFFFF, 0.45), lineWidth: rect.width * 0.02))
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
    }
}

// MARK: Concept 1: one line, three colored parts

struct OneLine: View {
    var inside: UInt32 = 0xFFFFFF
    var bridge: UInt32 = 0x214346
    var body: some View {
        Plate { s in
            let pw = s * 0.22, ph = s * 0.54, y0 = s * 0.20
            let left = CGRect(x: s * 0.205, y: y0, width: pw, height: ph)
            let right = CGRect(x: s * 0.575, y: y0, width: pw, height: ph)
            let w = s * 0.045
            let yA = s * 0.42, yB = s * 0.55
            // One path: across panel A, the S curve between the panels, across panel B.
            let a0 = CGPoint(x: left.minX + pw * 0.22, y: yA), a1 = CGPoint(x: left.maxX - pw * 0.06, y: yA)
            let b0 = CGPoint(x: right.minX + pw * 0.06, y: yB), b1 = CGPoint(x: right.maxX - pw * 0.22, y: yB)
            ZStack {
                Panel(rect: left)
                Panel(rect: right)
                Path { p in p.move(to: a0); p.addLine(to: a1) }
                    .stroke(hex(inside), style: StrokeStyle(lineWidth: w, lineCap: .round))
                Path { p in p.move(to: b0); p.addLine(to: b1) }
                    .stroke(hex(inside), style: StrokeStyle(lineWidth: w, lineCap: .round))
                Path { p in
                    p.move(to: a1)
                    p.addCurve(to: b0, control1: CGPoint(x: a1.x + s * 0.10, y: yA), control2: CGPoint(x: b0.x - s * 0.10, y: yB))
                }
                .stroke(hex(bridge), style: StrokeStyle(lineWidth: w, lineCap: .butt))
            }
        }
    }
}

// MARK: New concepts

/// Two pages overlapped, one line changed: red on the back page, green on the front one.
struct Pages: View {
    var body: some View {
        Plate(top: 0x3F7E86, bottom: 0x214346) { s in
            ZStack {
                page(s, x: s * 0.40, y: s * 0.44, rot: -8, mark: 0xE0795F)
                page(s, x: s * 0.58, y: s * 0.54, rot: 6, mark: 0x5FC7A6)
            }
        }
    }
    func page(_ s: CGFloat, x: CGFloat, y: CGFloat, rot: Double, mark: UInt32) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: s * 0.03, style: .continuous).fill(hex(0xFCFBF8))
            VStack(alignment: .leading, spacing: s * 0.035) {
                ForEach(0..<6, id: \.self) { i in
                    Capsule().fill(i == 2 ? hex(mark) : hex(0x214346, 0.22))
                        .frame(width: s * (i == 2 ? 0.26 : [0.24, 0.30, 0, 0.20, 0.28, 0.16][i]), height: s * 0.028)
                }
            }
            .padding(s * 0.045)
        }
        .frame(width: s * 0.38, height: s * 0.48)
        .rotationEffect(.degrees(rot))
        .shadow(color: .black.opacity(0.25), radius: s * 0.02, y: s * 0.01)
        .position(x: x, y: y)
    }
}

/// A delta made of two halves, A and B, in two tints of the accent.
struct Delta: View {
    var body: some View {
        Plate(top: 0x2C5A5E, bottom: 0x16302F) { s in
            let top = CGPoint(x: s * 0.5, y: s * 0.24), bl = CGPoint(x: s * 0.22, y: s * 0.74), br = CGPoint(x: s * 0.78, y: s * 0.74)
            let mid = CGPoint(x: s * 0.5, y: s * 0.74)
            ZStack {
                Path { p in p.move(to: top); p.addLine(to: bl); p.addLine(to: mid); p.closeSubpath() }.fill(hex(0xFFFFFF))
                Path { p in p.move(to: top); p.addLine(to: mid); p.addLine(to: br); p.closeSubpath() }.fill(hex(0x43B59E))
                Path { p in p.move(to: CGPoint(x: s * 0.5, y: s * 0.30)); p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.74)) }
                    .stroke(hex(0x214346), lineWidth: s * 0.012)
            }
        }
    }
}

/// Two columns of lines, like the minimap: one row out of step, joined by a short bridge.
struct Stripes: View {
    var body: some View {
        Plate(top: 0x4E8B8E, bottom: 0x214346) { s in
            ZStack {
                ForEach(0..<7, id: \.self) { i in
                    let y = s * (0.24 + Double(i) * 0.085)
                    let changed = i == 3
                    Capsule().fill(changed ? hex(0xFFFFFF) : hex(0xFFFFFF, 0.35))
                        .frame(width: s * 0.22, height: s * 0.04).position(x: s * 0.33, y: y)
                    Capsule().fill(changed ? hex(0x9EE6CF) : hex(0xFFFFFF, 0.35))
                        .frame(width: s * (changed ? 0.16 : 0.22), height: s * 0.04).position(x: s * (changed ? 0.64 : 0.67), y: y)
                }
                Capsule().fill(hex(0x214346)).frame(width: s * 0.10, height: s * 0.02).position(x: s * 0.50, y: s * (0.24 + 3 * 0.085))
            }
        }
    }
}

/// Five rows in two columns; on the right the three middle rows reach further, so the right
/// column draws a D. `graded` rounds the D (the middle row the longest). The drawing is
/// centered on the plate as a whole.
struct StripesD: View {
    var graded = false
    var dark = false
    var body: some View {
        Plate(top: dark ? 0x2C5A5E : 0x4E8B8E, bottom: dark ? 0x16302F : 0x214346) { s in
            let h = s * 0.055, gap = s * 0.115
            let leftW = s * 0.20, gutter = s * 0.07
            let rightW: [CGFloat] = graded ? [0.16, 0.25, 0.28, 0.25, 0.16] : [0.17, 0.26, 0.26, 0.26, 0.17]
            let total = leftW + gutter + rightW.max()! * s
            let x0 = (s - total) / 2
            let y0 = s / 2 - 2 * gap
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    let y = y0 + CGFloat(i) * gap
                    let changed = i == 2
                    Capsule().fill(changed ? hex(0xFFFFFF) : hex(0xFFFFFF, 0.38))
                        .frame(width: leftW, height: h).position(x: x0 + leftW / 2, y: y)
                    let w = rightW[i] * s
                    Capsule().fill(changed ? hex(0x9EE6CF) : hex(0xFFFFFF, 0.38))
                        .frame(width: w, height: h).position(x: x0 + leftW + gutter + w / 2, y: y)
                }
                Capsule().fill(hex(0x214346))
                    .frame(width: gutter + h, height: h * 0.45)
                    .position(x: x0 + leftW + gutter / 2, y: y0 + 2 * gap)
            }
        }
    }
}

struct DSheet: View {
    let rows: [(String, String, AnyView)] = [
        ("Righe-D-01", "Cinque righe; a destra le tre centrali sporgono alla stessa misura", AnyView(StripesD())),
        ("Righe-D-02", "Come sopra, con la riga centrale più lunga: la D si arrotonda", AnyView(StripesD(graded: true))),
        ("Righe-D-03", "La D arrotondata su fondo petrolio più scuro", AnyView(StripesD(graded: true, dark: true))),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona Nuovo-03 a forma di D").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 240, alignment: .leading)
                    rows[i].2.frame(width: 200, height: 200).padding(24).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 200, height: 200).padding(24).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 64, height: 64).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}


// MARK: Objects shaped like a D

/// The outline of a D: a straight stem on the left, a half round on the right.
struct DShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let radius = r.height / 2
        let stemX = r.maxX - radius
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: max(r.minX, stemX), y: r.minY))
        p.addArc(center: CGPoint(x: max(r.minX, stemX), y: r.midY), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// A D split down the middle into A (white) and B (mint); one band of B is shifted out of step.
struct DSplit: View {
    var body: some View {
        Plate(top: 0x3F7E86, bottom: 0x214346) { s in
            let r = CGRect(x: s * 0.27, y: s * 0.22, width: s * 0.48, height: s * 0.56)
            let cut = r.minX + r.width * 0.42
            ZStack {
                DShape().fill(hex(0xFFFFFF)).frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                    .mask(Rectangle().frame(width: cut - r.minX + 0.5, height: s).position(x: (r.minX + cut) / 2, y: s / 2))
                DShape().fill(hex(0x9EE6CF)).frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                    .mask(ZStack {
                        Rectangle().frame(width: r.maxX - cut, height: s).position(x: (cut + r.maxX) / 2, y: s / 2)
                    })
                    .mask(ZStack {
                        Rectangle().frame(width: s, height: r.minY + r.height * 0.45).position(x: s / 2, y: (r.minY + r.height * 0.45) / 2)
                        Rectangle().frame(width: s, height: s).position(x: s / 2, y: r.minY + r.height * 0.58 + s / 2)
                    })
                // The band out of step: the same slice of B, pushed right.
                DShape().fill(hex(0x43B59E)).frame(width: r.width, height: r.height).position(x: r.midX + s * 0.04, y: r.midY)
                    .mask(Rectangle().frame(width: r.maxX - cut, height: r.height * 0.13).position(x: (cut + r.maxX) / 2 + s * 0.04, y: r.minY + r.height * 0.515))
            }
        }
    }
}

/// A sheet (the stem) and a half-round sheet (the bowl) side by side, one line running across both.
struct DSheets: View {
    var body: some View {
        Plate(top: 0x4E8B8E, bottom: 0x214346) { s in
            let top = s * 0.22, h = s * 0.56
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.035, style: .continuous).fill(hex(0xFCFBF8))
                    .frame(width: s * 0.17, height: h).position(x: s * 0.335, y: top + h / 2)
                DShape().fill(hex(0xFCFBF8, 0.92)).frame(width: s * 0.30, height: h)
                    .position(x: s * 0.59, y: top + h / 2)
                ForEach(0..<5, id: \.self) { i in
                    let y = top + h * (0.2 + Double(i) * 0.15)
                    Capsule().fill(i == 2 ? hex(0xE0795F) : hex(0x214346, 0.25)).frame(width: s * 0.10, height: s * 0.022).position(x: s * 0.335, y: y)
                    let w = s * (i == 2 ? 0.20 : [0.16, 0.21, 0, 0.21, 0.16][i])
                    Capsule().fill(i == 2 ? hex(0x43B59E) : hex(0x214346, 0.25)).frame(width: w, height: s * 0.022).position(x: s * 0.47 + w / 2, y: y)
                }
            }
        }
    }
}

/// A file (the stem) and a half lens (the bowl): the lens shows the changed lines larger.
struct DLens: View {
    var body: some View {
        Plate(top: 0x4E8B8E, bottom: 0x2C5A5E) { s in
            let top = s * 0.22, h = s * 0.56
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.03, style: .continuous).fill(hex(0xFFFFFF, 0.9))
                    .frame(width: s * 0.13, height: h).position(x: s * 0.33, y: top + h / 2)
                DShape().stroke(hex(0xFFFFFF), lineWidth: s * 0.035).frame(width: s * 0.34, height: h)
                    .position(x: s * 0.52, y: top + h / 2)
                Capsule().fill(hex(0xE0795F)).frame(width: s * 0.14, height: s * 0.045).position(x: s * 0.52, y: top + h * 0.42)
                Capsule().fill(hex(0x9EE6CF)).frame(width: s * 0.18, height: s * 0.045).position(x: s * 0.54, y: top + h * 0.58)
            }
        }
    }
}

/// A D drawn by one line: the stem, then the bowl, which bends out of line in the middle.
struct DStroke: View {
    var body: some View {
        Plate(top: 0x3F7E86, bottom: 0x16302F) { s in
            let x0 = s * 0.30, y0 = s * 0.22, y1 = s * 0.78, rx = s * 0.36
            ZStack {
                Path { p in p.move(to: CGPoint(x: x0, y: y0)); p.addLine(to: CGPoint(x: x0, y: y1)) }
                    .stroke(hex(0xFFFFFF), style: StrokeStyle(lineWidth: s * 0.07, lineCap: .round))
                Path { p in
                    p.move(to: CGPoint(x: x0, y: y0))
                    p.addCurve(to: CGPoint(x: x0 + rx, y: s * 0.5), control1: CGPoint(x: x0 + rx * 0.75, y: y0), control2: CGPoint(x: x0 + rx, y: s * 0.33))
                    p.addCurve(to: CGPoint(x: x0, y: y1), control1: CGPoint(x: x0 + rx, y: s * 0.67), control2: CGPoint(x: x0 + rx * 0.75, y: y1))
                }
                .stroke(hex(0x9EE6CF), style: StrokeStyle(lineWidth: s * 0.07, lineCap: .round))
                Circle().fill(hex(0x214346)).frame(width: s * 0.05).position(x: x0 + rx, y: s * 0.5)
            }
        }
    }
}

/// Two overlapped shapes: a page (A) and a half round (B); where they overlap is the part in common.
struct DOverlap: View {
    var body: some View {
        Plate(top: 0x4E8B8E, bottom: 0x214346) { s in
            let top = s * 0.22, h = s * 0.56
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.04, style: .continuous).fill(hex(0xFFFFFF, 0.85))
                    .frame(width: s * 0.30, height: h).position(x: s * 0.40, y: top + h / 2)
                DShape().fill(hex(0x9EE6CF, 0.85)).frame(width: s * 0.34, height: h)
                    .position(x: s * 0.57, y: top + h / 2)
                    .blendMode(.multiply)
            }
            .compositingGroup()
        }
    }
}

/// The minimap as a D: a column of marks (the stem) and the bowl of changed lines beside it.
struct DMinimap: View {
    var body: some View {
        Plate(top: 0x4E8B8E, bottom: 0x2C5A5E) { s in
            let top = s * 0.22, h = s * 0.56
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.03, style: .continuous).fill(hex(0x16302F, 0.55))
                    .frame(width: s * 0.09, height: h).position(x: s * 0.31, y: top + h / 2)
                ForEach(0..<4, id: \.self) { i in
                    let colors: [UInt32] = [0x5C93D6, 0xE0795F, 0x5C93D6, 0x43B59E]
                    Capsule().fill(hex(colors[i])).frame(width: s * 0.06, height: s * 0.02).position(x: s * 0.31, y: top + h * (0.18 + Double(i) * 0.21))
                }
                DShape().stroke(hex(0xFFFFFF), style: StrokeStyle(lineWidth: s * 0.04, lineJoin: .round))
                    .frame(width: s * 0.36, height: h).position(x: s * 0.55, y: top + h / 2)
            }
        }
    }
}

struct DSheet2: View {
    let rows: [(String, String, AnyView)] = [
        ("Oggetto-D-01 · D divisa", "Una D tagliata in due: A bianca, B verde, con una fascia di B fuori passo", AnyView(DSplit())),
        ("Oggetto-D-02 · Fogli", "Un foglio dritto e uno a mezzaluna affiancati: la stessa riga cambia da rosso a verde", AnyView(DSheets())),
        ("Oggetto-D-03 · Lente", "Un file e una mezza lente: la lente ingrandisce le righe cambiate", AnyView(DLens())),
        ("Oggetto-D-04 · Tratto", "Una D disegnata con un tratto: asta bianca, pancia verde, un punto di unione", AnyView(DStroke())),
        ("Oggetto-D-05 · Sovrapposti", "Un foglio e una mezzaluna sovrapposti: la parte comune risulta più scura", AnyView(DOverlap())),
        ("Oggetto-D-06 · Minimap", "La minimap colorata come asta e la pancia della D accanto", AnyView(DMinimap())),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona: oggetti a forma di D").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 240, alignment: .leading)
                    rows[i].2.frame(width: 180, height: 180).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 180, height: 180).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 64, height: 64).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

// MARK: The ≠ sign that becomes a D

/// The two bars of an equals sign, closed on the right by a half round (a D), crossed by the
/// slash of ≠. Colors: plate, top bar, bottom bar, bowl, slash.
struct NotEqualD: View {
    var plateTop: UInt32 = 0x4E8B8E, plateBottom: UInt32 = 0x214346
    var topBar: UInt32 = 0xFFFFFF, bottomBar: UInt32 = 0xFFFFFF, bowl: UInt32 = 0xFFFFFF, slash: UInt32 = 0xFFFFFF
    var weight: CGFloat = 0.075
    var body: some View {
        Plate(top: plateTop, bottom: plateBottom) { s in
            let left = s * 0.22, stem = s * 0.58, yTop = s * 0.37, yBottom = s * 0.63
            let r = (yBottom - yTop) / 2
            let w = s * weight
            let style = StrokeStyle(lineWidth: w, lineCap: .round)
            ZStack {
                Path { p in p.move(to: CGPoint(x: left, y: yTop)); p.addLine(to: CGPoint(x: stem, y: yTop)) }
                    .stroke(hex(topBar), style: style)
                Path { p in p.move(to: CGPoint(x: left, y: yBottom)); p.addLine(to: CGPoint(x: stem, y: yBottom)) }
                    .stroke(hex(bottomBar), style: style)
                Path { p in
                    p.addArc(center: CGPoint(x: stem, y: s * 0.5), radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                }
                .stroke(hex(bowl), style: StrokeStyle(lineWidth: w, lineCap: .butt))
                Path { p in p.move(to: CGPoint(x: s * 0.50, y: s * 0.20)); p.addLine(to: CGPoint(x: s * 0.27, y: s * 0.80)) }
                    .stroke(hex(slash), style: style)
            }
        }
    }
}

struct NotEqualSheet: View {
    let rows: [(String, String, AnyView)] = [
        ("Diverso-D-01", "Il segno come nello schizzo: tutto bianco su petrolio", AnyView(NotEqualD())),
        ("Diverso-D-02", "Le due barre bianche, la pancia della D in petrolio scuro #214346, la barra obliqua verde", AnyView(NotEqualD(bowl: 0x214346, slash: 0x9EE6CF))),
        ("Diverso-D-03", "Barra di sopra bianca (A), barra di sotto verde (B): la D le unisce, l'obliqua le distingue", AnyView(NotEqualD(bottomBar: 0x9EE6CF, bowl: 0xD9F2EA))),
        ("Diverso-D-04", "In negativo: segno petrolio scuro su fondo chiaro, obliqua verde", AnyView(NotEqualD(plateTop: 0xF6F4EF, plateBottom: 0xDCEDEE, topBar: 0x214346, bottomBar: 0x214346, bowl: 0x214346, slash: 0x43B59E))),
        ("Diverso-D-05", "Tratto più sottile e fondo più scuro, per un segno più elegante", AnyView(NotEqualD(plateTop: 0x2C5A5E, plateBottom: 0x16302F, slash: 0x9EE6CF, weight: 0.05))),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona: il segno ≠ che diventa una D").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 240, alignment: .leading)
                    rows[i].2.frame(width: 180, height: 180).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 180, height: 180).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 64, height: 64).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

/// The ≠ that becomes a D, drawn on the owner's second sketch (a 1814-unit canvas): heavy
/// strokes (256 units), bars at 507 and 1323, the bowl reaching 1682, a steep slash from
/// (703, 248) to (450, 1610). Fitted into 60% of the plate and centered on its ink.
struct NotEqualD2: View {
    var plateTop: UInt32 = 0x4E8B8E, plateBottom: UInt32 = 0x214346
    var topBar: UInt32 = 0xFFFFFF, bottomBar: UInt32 = 0xFFFFFF, bowl: UInt32 = 0xFFFFFF, slash: UInt32 = 0xFFFFFF
    var weight: CGFloat = 256
    var body: some View {
        Plate(top: plateTop, bottom: plateBottom) { s in
            // The ink box of the sketch, strokes included: x 88...1810, y 118...1740.
            let inkW: CGFloat = 1722, inkH: CGFloat = 1622
            let k = s * 0.60 / max(inkW, inkH)
            let ox = (s - inkW * k) / 2 - 88 * k, oy = (s - inkH * k) / 2 - 118 * k
            let pt = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * k, y: oy + y * k) }
            let w = weight * k
            let butt = StrokeStyle(lineWidth: w, lineCap: .butt)
            ZStack {
                // The bars end square a little inside the bowl (no seam at the join); their left
                // ends are round.
                Path { p in p.move(to: pt(216, 507)); p.addLine(to: pt(1262, 507)) }.stroke(hex(topBar), style: butt)
                Circle().fill(hex(topBar)).frame(width: w, height: w).position(pt(216, 507))
                Path { p in p.move(to: pt(216, 1323)); p.addLine(to: pt(1262, 1323)) }.stroke(hex(bottomBar), style: butt)
                Circle().fill(hex(bottomBar)).frame(width: w, height: w).position(pt(216, 1323))
                Path { p in
                    p.move(to: pt(1250, 507))
                    p.addCurve(to: pt(1682, 915), control1: pt(1520, 507), control2: pt(1682, 690))
                    p.addCurve(to: pt(1250, 1323), control1: pt(1682, 1140), control2: pt(1520, 1323))
                }
                .stroke(hex(bowl), style: butt)
                Path { p in p.move(to: pt(703, 248)); p.addLine(to: pt(450, 1610)) }
                    .stroke(hex(slash), style: StrokeStyle(lineWidth: w, lineCap: .round))
            }
        }
    }
}

struct NotEqualSheet2: View {
    let rows: [(String, String, AnyView)] = [
        ("Diverso-D2-01", "Le proporzioni del nuovo schizzo, tutto bianco su petrolio", AnyView(NotEqualD2())),
        ("Diverso-D2-02", "Barre bianche, pancia petrolio scuro #214346, obliqua verde", AnyView(NotEqualD2(bowl: 0x214346, slash: 0x9EE6CF))),
        ("Diverso-D2-03", "Barra di sopra bianca (A), di sotto verde (B), pancia verde chiarissimo", AnyView(NotEqualD2(bottomBar: 0x9EE6CF, bowl: 0xD9F2EA))),
        ("Diverso-D2-04", "In negativo: petrolio scuro su fondo chiaro, obliqua verde", AnyView(NotEqualD2(plateTop: 0xF6F4EF, plateBottom: 0xDCEDEE, topBar: 0x214346, bottomBar: 0x214346, bowl: 0x214346, slash: 0x43B59E))),
        ("Diverso-D2-05", "Fondo petrolio scuro, segno bianco, obliqua verde", AnyView(NotEqualD2(plateTop: 0x2C5A5E, plateBottom: 0x16302F, slash: 0x9EE6CF))),
        ("Diverso-D2-06", "Tratto un po' più leggero (200 invece di 256) per i formati piccoli", AnyView(NotEqualD2(slash: 0x9EE6CF, weight: 200))),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona: ≠ che diventa D, proporzioni del secondo schizzo").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 240, alignment: .leading)
                    rows[i].2.frame(width: 180, height: 180).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 180, height: 180).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 64, height: 64).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

/// The ≠ that becomes a D in its final shape (the owner's third sketch, a 1522 × 1763 canvas,
/// strokes 275 wide): the top bar runs to 1030 and turns down into the bowl, whose right side
/// is straight from 820 to 940 at x 1372; the bowl then sweeps wide into the shorter bottom bar,
/// which starts at 700. One continuous stroke from the top bar's left end to the bottom bar's,
/// and the slash from (537, 140) to (303, 1595). Fitted into 62% of the plate, centered on its ink.
struct NotEqualD3: View {
    var plateTop: UInt32 = 0x4E8B8E, plateBottom: UInt32 = 0x214346
    var upper: UInt32 = 0xFFFFFF, lower: UInt32 = 0xFFFFFF, slash: UInt32 = 0xFFFFFF
    var body: some View {
        Plate(top: plateTop, bottom: plateBottom) { s in
            // Ink box of the sketch, strokes included: x 2...1510, y 2...1733.
            let inkW: CGFloat = 1508, inkH: CGFloat = 1731
            let k = s * 0.62 / max(inkW, inkH)
            let ox = (s - inkW * k) / 2 - 2 * k, oy = (s - inkH * k) / 2 - 2 * k
            let pt = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * k, y: oy + y * k) }
            let style = StrokeStyle(lineWidth: 275 * k, lineCap: .round, lineJoin: .round)
            ZStack {
                // The upper half: top bar and the bowl down to the middle of its straight side.
                Path { p in
                    p.move(to: pt(147, 360))
                    p.addLine(to: pt(1030, 360))
                    p.addCurve(to: pt(1372, 820), control1: pt(1215, 360), control2: pt(1372, 570))
                    p.addLine(to: pt(1372, 880))
                }
                .stroke(hex(upper), style: StrokeStyle(lineWidth: 275 * k, lineCap: .round, lineJoin: .round))
                // The lower half: the rest of the bowl and the bottom bar.
                Path { p in
                    p.move(to: pt(1372, 880))
                    p.addLine(to: pt(1372, 940))
                    p.addCurve(to: pt(700, 1385), control1: pt(1372, 1200), control2: pt(1060, 1385))
                    p.addLine(to: pt(140, 1385))
                }
                .stroke(hex(lower), style: style)
                Path { p in p.move(to: pt(537, 140)); p.addLine(to: pt(303, 1595)) }
                    .stroke(hex(slash), style: style)
            }
        }
    }
}

struct NotEqualSheet3: View {
    let rows: [(String, String, AnyView)] = [
        ("Diverso-D3-01", "La forma definitiva: tutto bianco su petrolio", AnyView(NotEqualD3())),
        ("Diverso-D3-02", "D bianca, obliqua verde", AnyView(NotEqualD3(slash: 0x9EE6CF))),
        ("Diverso-D3-03", "Metà alta bianca (A), metà bassa verde (B), obliqua bianca", AnyView(NotEqualD3(lower: 0x9EE6CF))),
        ("Diverso-D3-04", "In negativo: petrolio scuro su fondo chiaro, obliqua verde", AnyView(NotEqualD3(plateTop: 0xF6F4EF, plateBottom: 0xDCEDEE, upper: 0x214346, lower: 0x214346, slash: 0x43B59E))),
        ("Diverso-D3-05", "Fondo petrolio scuro, D bianca, obliqua verde", AnyView(NotEqualD3(plateTop: 0x2C5A5E, plateBottom: 0x16302F, slash: 0x9EE6CF))),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona: ≠ che diventa D, forma definitiva").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 240, alignment: .leading)
                    rows[i].2.frame(width: 200, height: 200).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 200, height: 200).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 64, height: 64).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

/// The ≠ that becomes a D, constructed from scratch on the third sketch's proportions
/// (units of a 1522 × 1763 canvas, stroke 270):
/// - bars at y 360 and 1385, both starting at x 145;
/// - the right side straight at x 1372 between y 812 and 933 (120 units);
/// - two quarter ellipses joining the side to the bars, tangent at both ends: on top radii
///   340 × 452, so the top bar runs to 1032; below radii 680 × 452 (twice as wide), so the
///   bottom bar stops at 692 and the bowl sweeps wide into it;
/// - the slash a straight line at about 9° from vertical, crossing the middle of the height at
///   x 419 and reaching 215 units past each bar.
enum NotEqualDGeometry {
    static let stroke: CGFloat = 270
    static let left: CGFloat = 145, top: CGFloat = 360, bottom: CGFloat = 1385, right: CGFloat = 1372
    static let straight: CGFloat = 120
    static var ry: CGFloat { (bottom - top - straight) / 2 }
    static let rxTop: CGFloat = 340, rxBottom: CGFloat = 680
    static let slashSlope: CGFloat = -234.0 / 1455.0, slashMidX: CGFloat = 419, overshoot: CGFloat = 215
    static let kappa: CGFloat = 0.5522847

    static func dPath(_ pt: (CGFloat, CGFloat) -> CGPoint) -> Path {
        var p = Path()
        let yTopSide = top + ry, yBottomSide = bottom - ry
        p.move(to: pt(left, top))
        p.addLine(to: pt(right - rxTop, top))
        p.addCurve(to: pt(right, yTopSide), control1: pt(right - rxTop + kappa * rxTop, top), control2: pt(right, yTopSide - kappa * ry))
        p.addLine(to: pt(right, yBottomSide))
        p.addCurve(to: pt(right - rxBottom, bottom), control1: pt(right, yBottomSide + kappa * ry), control2: pt(right - rxBottom + kappa * rxBottom, bottom))
        p.addLine(to: pt(left, bottom))
        return p
    }

    static var slashEnds: (CGPoint, CGPoint) {
        let mid = (top + bottom) / 2
        let y0 = top - overshoot, y1 = bottom + overshoot
        return (CGPoint(x: slashMidX + slashSlope * (y0 - mid), y: y0), CGPoint(x: slashMidX + slashSlope * (y1 - mid), y: y1))
    }

    static func slashPath(_ pt: (CGFloat, CGFloat) -> CGPoint) -> Path {
        let (a, b) = slashEnds
        var p = Path(); p.move(to: pt(a.x, a.y)); p.addLine(to: pt(b.x, b.y)); return p
    }

    /// Ink box, strokes included.
    static var ink: CGRect {
        let (a, b) = slashEnds, h = stroke / 2
        let minX = min(left, b.x) - h, maxX = right + h
        return CGRect(x: minX, y: a.y - h, width: maxX - minX, height: (b.y + h) - (a.y - h))
    }
}

struct NotEqualD4: View {
    var plateTop: UInt32 = 0x4E8B8E, plateBottom: UInt32 = 0x214346
    var glyph: UInt32 = 0xFFFFFF, slash: UInt32 = 0x9EE6CF
    var fill: CGFloat = 0.62
    var body: some View {
        Plate(top: plateTop, bottom: plateBottom) { s in
            let g = NotEqualDGeometry.self, ink = g.ink
            let k = s * fill / max(ink.width, ink.height)
            let ox = (s - ink.width * k) / 2 - ink.minX * k, oy = (s - ink.height * k) / 2 - ink.minY * k
            let pt = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * k, y: oy + y * k) }
            let style = StrokeStyle(lineWidth: g.stroke * k, lineCap: .round, lineJoin: .round)
            ZStack {
                g.dPath(pt).stroke(hex(glyph), style: style)
                g.slashPath(pt).stroke(hex(slash), style: style)
            }
        }
    }
}

/// The construction drawn large: the shape in grey, its center lines, and the two ellipses.
struct NotEqualDConstruction: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            let g = NotEqualDGeometry.self, ink = g.ink
            let k = s * 0.8 / max(ink.width, ink.height)
            let ox = (s - ink.width * k) / 2 - ink.minX * k, oy = (s - ink.height * k) / 2 - ink.minY * k
            let pt = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * k, y: oy + y * k) }
            ZStack {
                Rectangle().fill(hex(0xFFFFFF))
                g.dPath(pt).stroke(hex(0xDDE3E2), style: StrokeStyle(lineWidth: g.stroke * k, lineCap: .round, lineJoin: .round))
                g.slashPath(pt).stroke(hex(0xDDE3E2), style: StrokeStyle(lineWidth: g.stroke * k, lineCap: .round))
                // The two ellipses the corners are cut from.
                Ellipse().stroke(hex(0x43B59E), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(width: 2 * g.rxTop * k, height: 2 * g.ry * k)
                    .position(pt(g.right - g.rxTop, g.top + g.ry))
                Ellipse().stroke(hex(0xE0795F), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(width: 2 * g.rxBottom * k, height: 2 * g.ry * k)
                    .position(pt(g.right - g.rxBottom, g.bottom - g.ry))
                g.dPath(pt).stroke(hex(0x214346), lineWidth: 1.5)
                g.slashPath(pt).stroke(hex(0x214346), lineWidth: 1.5)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct NotEqualSheet4: View {
    let rows: [(String, String, AnyView)] = [
        ("Diverso-D4-01", "Ridisegnata da zero: D bianca, obliqua verde", AnyView(NotEqualD4())),
        ("Diverso-D4-02", "Tutto bianco", AnyView(NotEqualD4(slash: 0xFFFFFF))),
        ("Diverso-D4-03", "In negativo: petrolio scuro su fondo chiaro, obliqua verde", AnyView(NotEqualD4(plateTop: 0xF6F4EF, plateBottom: 0xDCEDEE, glyph: 0x214346, slash: 0x43B59E))),
        ("Diverso-D4-04", "Fondo petrolio scuro", AnyView(NotEqualD4(plateTop: 0x2C5A5E, plateBottom: 0x16302F))),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona: ≠ che diventa D, ridisegnata da zero").font(.system(size: 20, weight: .bold))
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Costruzione").font(.system(size: 14, weight: .bold))
                    Text("Tratto 270 unità. Barre a 360 e 1385, partono entrambe da 145. Lato destro dritto per 120 unità. Angolo alto: quarto d'ellisse 340 × 452; angolo basso: 680 × 452, largo il doppio, perciò la barra di sotto è più corta. Obliqua dritta a circa 9° dalla verticale, sporge di 215 unità oltre ogni barra.")
                        .font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                }
                .frame(width: 240, alignment: .leading)
                NotEqualDConstruction().frame(width: 420, height: 420)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(hex(0xDAD9D5)))
            }
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 240, alignment: .leading)
                    rows[i].2.frame(width: 200, height: 200).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 200, height: 200).padding(22).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 64, height: 64).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

/// The ≠ that becomes a D, designed rather than traced. The sketch only gives the stroke
/// (270), the height between the bars, the right edge, how far each bar runs before turning,
/// and the slash. The bowl is two quarters of a superellipse (|x/a|^n + |y/b|^n = 1) meeting at
/// half height: a superellipse leaves a straight line, and meets the other quarter, with no
/// jump in curvature, so the stroke turns smoothly with no visible join. `rxTop` / `rxBottom`
/// set how far each bar runs before the turn; equal values give a symmetric D.
struct HarmonicD {
    var n: CGFloat = 2.6
    var rxTop: CGFloat = 340, rxBottom: CGFloat = 680
    static let stroke: CGFloat = 270
    static let left: CGFloat = 145, top: CGFloat = 360, bottom: CGFloat = 1385, right: CGFloat = 1372
    var ry: CGFloat { (Self.bottom - Self.top) / 2 }

    func dPath(_ pt: (CGFloat, CGFloat) -> CGPoint) -> Path {
        var p = Path()
        p.move(to: pt(Self.left, Self.top))
        p.addLine(to: pt(Self.right - rxTop, Self.top))
        let steps = 240
        // Upper quarter: from straight up (the bar) to straight right (the side).
        let cy = Self.top + ry
        for i in 1...steps {
            let t = Double(i) / Double(steps) * .pi / 2          // 0 → 90°
            let x = Self.right - rxTop + rxTop * CGFloat(pow(sin(t), 2 / Double(n)))
            let y = cy - ry * CGFloat(pow(cos(t), 2 / Double(n)))
            p.addLine(to: pt(x, y))
        }
        // Lower quarter: from straight right back to straight left (the bottom bar).
        for i in 1...steps {
            let t = Double(i) / Double(steps) * .pi / 2
            let x = Self.right - rxBottom + rxBottom * CGFloat(pow(cos(t), 2 / Double(n)))
            let y = cy + ry * CGFloat(pow(sin(t), 2 / Double(n)))
            p.addLine(to: pt(x, y))
        }
        p.addLine(to: pt(Self.left, Self.bottom))
        return p
    }

    func slashPath(_ pt: (CGFloat, CGFloat) -> CGPoint) -> Path { NotEqualDGeometry.slashPath(pt) }
    static var ink: CGRect { NotEqualDGeometry.ink }
}

struct HarmonicIcon: View {
    var d = HarmonicD()
    var plateTop: UInt32 = 0x4E8B8E, plateBottom: UInt32 = 0x214346
    var glyph: UInt32 = 0xFFFFFF, slash: UInt32 = 0x9EE6CF
    var body: some View {
        Plate(top: plateTop, bottom: plateBottom) { s in
            let ink = HarmonicD.ink
            let k = s * 0.62 / max(ink.width, ink.height)
            let ox = (s - ink.width * k) / 2 - ink.minX * k, oy = (s - ink.height * k) / 2 - ink.minY * k
            let pt = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * k, y: oy + y * k) }
            let style = StrokeStyle(lineWidth: HarmonicD.stroke * k, lineCap: .round, lineJoin: .round)
            ZStack {
                d.dPath(pt).stroke(hex(glyph), style: style)
                d.slashPath(pt).stroke(hex(slash), style: style)
            }
        }
    }
}

/// The shape large on white, its center line in dark petrol, for judging the curve.
struct HarmonicLarge: View {
    var d = HarmonicD()
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width, ink = HarmonicD.ink
            let k = s * 0.8 / max(ink.width, ink.height)
            let ox = (s - ink.width * k) / 2 - ink.minX * k, oy = (s - ink.height * k) / 2 - ink.minY * k
            let pt = { (x: CGFloat, y: CGFloat) in CGPoint(x: ox + x * k, y: oy + y * k) }
            ZStack {
                Rectangle().fill(hex(0xFFFFFF))
                d.dPath(pt).stroke(hex(0x161B1C), style: StrokeStyle(lineWidth: HarmonicD.stroke * k, lineCap: .round, lineJoin: .round))
                d.slashPath(pt).stroke(hex(0x161B1C), style: StrokeStyle(lineWidth: HarmonicD.stroke * k, lineCap: .round))
                d.dPath(pt).stroke(hex(0x43B59E), lineWidth: 1)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct HarmonicSheet: View {
    let rows: [(String, String, HarmonicD)] = [
        ("Armonica-01", "Proporzioni del riferimento (barra di sotto più corta), curva a superellisse n = 2,6", HarmonicD()),
        ("Armonica-02", "Come la 01 ma simmetrica: le due barre girano allo stesso punto", HarmonicD(rxTop: 500, rxBottom: 500)),
        ("Armonica-03", "Proporzioni del riferimento, curva più piena e squadrata (n = 3,2)", HarmonicD(n: 3.2)),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Difform · icona: ≠ che diventa D, curva disegnata").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(alignment: .center, spacing: 24) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 220, alignment: .leading)
                    HarmonicLarge(d: rows[i].2).frame(width: 300, height: 300)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(hex(0xDAD9D5)))
                    HarmonicIcon(d: rows[i].2).frame(width: 200, height: 200).padding(20).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    HarmonicIcon(d: rows[i].2).frame(width: 200, height: 200).padding(20).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    VStack(spacing: 12) {
                        HarmonicIcon(d: rows[i].2).frame(width: 64, height: 64)
                        HarmonicIcon(d: rows[i].2).frame(width: 32, height: 32)
                    }
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

/// A lens over the line between two panels: what it magnifies is the difference.
struct Lens: View {
    var body: some View {
        Plate(top: 0x4E8B8E, bottom: 0x2C5A5E) { s in
            ZStack {
                Panel(rect: CGRect(x: s * 0.20, y: s * 0.22, width: s * 0.26, height: s * 0.50))
                Panel(rect: CGRect(x: s * 0.54, y: s * 0.22, width: s * 0.26, height: s * 0.50))
                Circle().fill(hex(0xFFFFFF, 0.92)).frame(width: s * 0.34).position(x: s * 0.5, y: s * 0.46)
                HStack(spacing: s * 0.02) {
                    Capsule().fill(hex(0xE0795F)).frame(width: s * 0.09, height: s * 0.035)
                    Image(systemName: "arrow.right").font(.system(size: s * 0.05, weight: .heavy)).foregroundStyle(hex(0x214346))
                    Capsule().fill(hex(0x43B59E)).frame(width: s * 0.09, height: s * 0.035)
                }
                .position(x: s * 0.5, y: s * 0.46)
                Capsule().fill(hex(0xFFFFFF, 0.92)).frame(width: s * 0.05, height: s * 0.16)
                    .rotationEffect(.degrees(-45)).position(x: s * 0.66, y: s * 0.64)
            }
        }
    }
}

struct Sheet: View {
    let rows: [(String, String, AnyView)] = [
        ("Linea-01", "Un tratto unico: bianco dentro i pannelli, petrolio scuro #214346 nel ponte", AnyView(OneLine())),
        ("Linea-02", "Stesso tratto, ponte in verde accento #43B59E per più contrasto", AnyView(OneLine(bridge: 0x43B59E))),
        ("Nuovo-01 · Fogli", "Due fogli sovrapposti, la stessa riga cambiata in rosso e in verde", AnyView(Pages())),
        ("Nuovo-02 · Delta", "Una delta divisa in due metà, A bianca e B verde", AnyView(Delta())),
        ("Nuovo-03 · Righe", "Due colonne di righe come la minimap, una fuori passo unita da un ponte", AnyView(Stripes())),
        ("Nuovo-04 · Lente", "Una lente sopra i due pannelli: ingrandisce la differenza", AnyView(Lens())),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Difform · icona: proposte").font(.system(size: 20, weight: .bold))
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rows[i].0).font(.system(size: 14, weight: .bold))
                        Text(rows[i].1).font(.system(size: 12)).foregroundStyle(hex(0x5B6360)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(width: 260, alignment: .leading)
                    rows[i].2.frame(width: 170, height: 170).padding(24).background(RoundedRectangle(cornerRadius: 16).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 170, height: 170).padding(24).background(RoundedRectangle(cornerRadius: 16).fill(hex(0x1E1E1E)))
                    rows[i].2.frame(width: 48, height: 48).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(hex(0xF3F1EE)))
                    rows[i].2.frame(width: 32, height: 32).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(hex(0x1E1E1E)))
                }
            }
        }
        .foregroundStyle(hex(0x1A1C1B))
        .padding(32)
        .background(hex(0xFCFBF8))
    }
}

MainActor.assumeIsolated {
    let which = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""
    let r = ImageRenderer(content: which == "d" ? AnyView(DSheet()) : (which == "d2" ? AnyView(DSheet2()) : (which == "ne" ? AnyView(NotEqualSheet()) : (which == "ne2" ? AnyView(NotEqualSheet2()) : (which == "ne3" ? AnyView(NotEqualSheet3()) : (which == "ne3-icon" ? AnyView(NotEqualD3(slash: 0x9EE6CF).frame(width: 512, height: 512).padding(40)) : (which == "ne4" ? AnyView(NotEqualSheet4()) : (which == "harmonic" ? AnyView(HarmonicSheet()) : AnyView(Sheet())))))))))
    r.scale = 2
    guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { fatalError("render failed") }
    try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
