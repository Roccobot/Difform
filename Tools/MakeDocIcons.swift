// Draws the document icons of Difform's two file types as 1024-pixel PNGs: the system's sheet
// with its top right corner folded, filled with the app icon's teal gradient, and in white two
// documents side by side (.dre, references to two files) or a package (.difform), with the
// extension underneath.
//   swift Tools/MakeDocIcons.swift <output folder>   (writes dre.png and difform.png)
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let side = 1024
let top = NSColor(srgbRed: 0x5C / 255.0, green: 0xC3 / 255.0, blue: 0xCB / 255.0, alpha: 1)
let bottom = NSColor(srgbRed: 0x00 / 255.0, green: 0x72 / 255.0, blue: 0x7B / 255.0, alpha: 1)
let ink = NSColor(srgbRed: 0xF2 / 255.0, green: 0xFA / 255.0, blue: 0xF8 / 255.0, alpha: 1)

/// A sheet with its top right corner folded, in a rectangle (y upwards), and its fold.
func sheet(_ r: CGRect, fold: CGFloat, radius: CGFloat) -> (page: CGPath, flap: CGPath) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: r.minX + radius, y: r.maxY))
    p.addLine(to: CGPoint(x: r.maxX - fold, y: r.maxY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - fold))
    p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: radius)
    p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: radius)
    p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: radius)
    p.closeSubpath()
    let f = CGMutablePath()
    let corner = radius * 0.45
    f.move(to: CGPoint(x: r.maxX - fold, y: r.maxY))
    f.addLine(to: CGPoint(x: r.maxX - fold, y: r.maxY - fold + corner))
    f.addQuadCurve(to: CGPoint(x: r.maxX - fold + corner, y: r.maxY - fold), control: CGPoint(x: r.maxX - fold, y: r.maxY - fold))
    f.addLine(to: CGPoint(x: r.maxX, y: r.maxY - fold))
    f.closeSubpath()
    return (p, f)
}

func draw(_ name: String, label: String, emblem: (CGContext) -> Void) throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let g = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = g
    let c = g.cgContext
    // The sheet's proportions follow macOS document icons (about 0.62 by 0.82 of the canvas).
    let page = CGRect(x: 196, y: 92, width: 632, height: 840)
    let shape = sheet(page, fold: 190, radius: 52)
    // Soft shadow under the sheet.
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: NSColor.black.withAlphaComponent(0.28).cgColor)
    c.addPath(shape.page); c.setFillColor(bottom.cgColor); c.fillPath()
    c.restoreGState()
    // The app icon's gradient, top to bottom.
    c.saveGState()
    c.addPath(shape.page); c.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(gradient, start: CGPoint(x: 0, y: page.maxY), end: CGPoint(x: 0, y: page.minY), options: [])
    // A faint light edge along the top, as on the icon's glass.
    c.setStrokeColor(NSColor.white.withAlphaComponent(0.25).cgColor); c.setLineWidth(6)
    c.addPath(shape.page); c.strokePath()
    c.restoreGState()
    // The fold: lighter, with its own small shadow on the sheet.
    c.saveGState()
    c.setShadow(offset: CGSize(width: -6, height: -8), blur: 18, color: NSColor.black.withAlphaComponent(0.25).cgColor)
    c.addPath(shape.flap); c.setFillColor(NSColor(srgbRed: 0.62, green: 0.86, blue: 0.88, alpha: 1).cgColor); c.fillPath()
    c.restoreGState()

    emblem(c)

    // The extension, under the emblem.
    let font = NSFont.systemFont(ofSize: label.count > 4 ? 92 : 108, weight: .bold)
    let text = NSAttributedString(string: label, attributes: [.font: font, .foregroundColor: ink, .kern: 2])
    let size = text.size()
    text.draw(at: CGPoint(x: page.midX - size.width / 2, y: page.minY + 92))
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent("\(name).png"))
}

/// Two small documents side by side, each with lines of text, one line of each set apart as a
/// difference.
func twoDocuments(_ c: CGContext) {
    let w: CGFloat = 186, h: CGFloat = 244, gap: CGFloat = 34
    let y: CGFloat = 470
    for (i, x) in [512 - gap / 2 - w, 512 + gap / 2].enumerated() {
        let r = CGRect(x: x, y: y, width: w, height: h)
        let doc = sheet(r, fold: 56, radius: 18)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: NSColor.black.withAlphaComponent(0.22).cgColor)
        c.addPath(doc.page); c.setFillColor(ink.cgColor); c.fillPath()
        c.restoreGState()
        c.addPath(doc.flap); c.setFillColor(NSColor(srgbRed: 0.78, green: 0.9, blue: 0.9, alpha: 1).cgColor); c.fillPath()
        // Lines of text in the icon's teal; the third differs between the two (accent green).
        let lines: [CGFloat] = [0.62, 0.8, 0.7, 0.86, 0.5]
        for (j, length) in lines.enumerated() {
            let ly = r.maxY - 82 - CGFloat(j) * 32
            let lw = (w - 52) * (j == 2 && i == 1 ? 0.92 : length)
            let bar = CGPath(roundedRect: CGRect(x: r.minX + 26, y: ly, width: lw, height: 14), cornerWidth: 7, cornerHeight: 7, transform: nil)
            c.addPath(bar)
            c.setFillColor((j == 2 ? NSColor(srgbRed: 0x43 / 255.0, green: 0xB5 / 255.0, blue: 0x9E / 255.0, alpha: 1)
                                    : bottom.withAlphaComponent(0.55)).cgColor)
            c.fillPath()
        }
    }
}

/// A package (the system's shipping box), in white.
func package(_ c: CGContext) {
    let config = NSImage.SymbolConfiguration(pointSize: 250, weight: .medium).applying(.init(paletteColors: [ink]))
    let symbol = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    let s = symbol.size
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: NSColor.black.withAlphaComponent(0.22).cgColor)
    symbol.draw(in: CGRect(x: 512 - s.width / 2, y: 590 - s.height / 2, width: s.width, height: s.height))
    c.restoreGState()
}

try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
try draw("dre", label: "DRE", emblem: twoDocuments)
try draw("difform", label: "DIFFORM", emblem: package)
print("Wrote dre.png and difform.png in \(out.path)")
