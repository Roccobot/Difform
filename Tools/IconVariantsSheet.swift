// Draws the sheet of the icon's four appearances (light, dark, monochrome, clear glass) from
// the SVGs in Assets/Icon/Colori-06, each on the kind of background macOS shows it on.
// Usage: swift Tools/IconVariantsSheet.swift out.png [folder] [title]
import AppKit

let folder = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "Assets/Icon/Colori-06"
let sheetTitle = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : "Difform · icona Colori-06 nelle quattro versioni"
let variants: [(file: String, title: String, note: String, dark: Bool, wallpaper: Bool)] = [
    ("Difform-chiara", "Chiara", "Fondo #5CC3CB → #00727B, segno avorio #FCFBF8", false, false),
    ("Difform-scura", "Scura", "Fondo petrolio quasi nero, segno #00A3AE → #7FD9DF", true, false),
    ("Difform-mono", "Monocromatica", "Grigi: macOS la colora con la tinta scelta", true, false),
    ("Difform-vetro", "Vetro", "Fondo bianco al 16 % con bordo, segno bianco al 92 % (ciò che c'è dietro traspare)", false, true),
]

let cell: CGFloat = 340, pad: CGFloat = 36, titleH: CGFloat = 80, labelH: CGFloat = 78, smallH: CGFloat = 120
let W = pad * 2 + cell * CGFloat(variants.count)
let H = titleH + cell + labelH + smallH + pad
let sheet = NSImage(size: NSSize(width: W, height: H))
sheet.lockFocus()
NSColor(srgbRed: 0xFC / 255, green: 0xFB / 255, blue: 0xF8 / 255, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()

func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ gray: CGFloat, at p: NSPoint, width: CGFloat? = nil) {
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor(white: gray, alpha: 1)]
    if let width { (s as NSString).draw(in: NSRect(x: p.x, y: p.y, width: width, height: 40), withAttributes: attrs) }
    else { (s as NSString).draw(at: p, withAttributes: attrs) }
}
text(sheetTitle, 26, .bold, 0.1, at: NSPoint(x: pad, y: H - 56))

for (i, v) in variants.enumerated() {
    let x = pad + CGFloat(i) * cell
    let box = NSRect(x: x + 10, y: H - titleH - cell + 10, width: cell - 20, height: cell - 20)
    let shape = NSBezierPath(roundedRect: box, xRadius: 18, yRadius: 18)
    if v.wallpaper {
        // A colorful backdrop, like a desktop picture, so the glass shows what is behind it.
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        NSGradient(colors: [NSColor(srgbRed: 0.95, green: 0.55, blue: 0.35, alpha: 1),
                            NSColor(srgbRed: 0.55, green: 0.35, blue: 0.85, alpha: 1),
                            NSColor(srgbRed: 0.20, green: 0.60, blue: 0.85, alpha: 1)])!.draw(in: box, angle: -45)
        NSGraphicsContext.restoreGraphicsState()
    } else {
        (v.dark ? NSColor(white: 0.118, alpha: 1) : NSColor(srgbRed: 0xF3 / 255, green: 0xF1 / 255, blue: 0xEE / 255, alpha: 1)).setFill()
        shape.fill()
    }
    let icon = NSImage(contentsOfFile: "\(folder)/\(v.file).svg")
    icon?.draw(in: box.insetBy(dx: 26, dy: 26))
    text(v.title, 17, .bold, 0.1, at: NSPoint(x: x + 12, y: H - titleH - cell - 26))
    text(v.note, 12, .regular, 0.35, at: NSPoint(x: x + 12, y: H - titleH - cell - labelH + 4), width: cell - 24)
    // The same icon small, as in the Dock and in Finder lists, on the same kind of background.
    let strip = NSRect(x: x + 10, y: pad - 12, width: cell - 20, height: 120)
    let stripShape = NSBezierPath(roundedRect: strip, xRadius: 14, yRadius: 14)
    if v.wallpaper {
        NSGraphicsContext.saveGraphicsState()
        stripShape.addClip()
        NSGradient(colors: [NSColor(srgbRed: 0.95, green: 0.55, blue: 0.35, alpha: 1),
                            NSColor(srgbRed: 0.55, green: 0.35, blue: 0.85, alpha: 1),
                            NSColor(srgbRed: 0.20, green: 0.60, blue: 0.85, alpha: 1)])!.draw(in: strip, angle: -20)
        NSGraphicsContext.restoreGraphicsState()
    } else {
        (v.dark ? NSColor(white: 0.118, alpha: 1) : NSColor(srgbRed: 0xF3 / 255, green: 0xF1 / 255, blue: 0xEE / 255, alpha: 1)).setFill()
        stripShape.fill()
    }
    var sx = x + 24
    for size: CGFloat in [96, 48, 24] {
        let r = NSRect(x: sx, y: strip.midY - size / 2, width: size, height: size)
        icon?.draw(in: r)
        sx += size + 18
    }
}
sheet.unlockFocus()
let rep = NSBitmapImageRep(data: sheet.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
