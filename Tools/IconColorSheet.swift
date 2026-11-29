// Draws the sheet of color proposals for the owner's icon (Assets/Icon/Rocco/Difform-colori-NN.svg).
// Usage: swift Tools/IconColorSheet.swift out.png   (labels in /tmp/dt/labels.txt: "Colori-NN|description")
import AppKit
let labels = try! String(contentsOfFile: "/tmp/dt/labels.txt", encoding: .utf8).split(separator: "\n").map { $0.split(separator: "|").map(String.init) }
let cols = 4, cell = 300, labelH = 70, pad = 30, titleH = 70
let rows = (labels.count + cols - 1) / cols
let W = pad * 2 + cols * cell, H = titleH + pad + rows * (cell + labelH)
let img = NSImage(size: NSSize(width: W, height: H))
img.lockFocus()
NSColor(srgbRed: 0xFC/255, green: 0xFB/255, blue: 0xF8/255, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()
let title: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 24, weight: .bold), .foregroundColor: NSColor(white: 0.1, alpha: 1)]
("Difform · proposte di colore sulla tua icona" as NSString).draw(at: NSPoint(x: pad, y: H - 50), withAttributes: title)
let bold: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .bold), .foregroundColor: NSColor(white: 0.1, alpha: 1)]
let small: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor(white: 0.35, alpha: 1)]
for (i, l) in labels.enumerated() {
    let r = i / cols, c = i % cols
    let x = pad + c * cell, yTop = H - titleH - pad - r * (cell + labelH)
    let id = l[0].replacingOccurrences(of: "Colori-", with: "")
    let bg = NSRect(x: x + 10, y: yTop - cell + 10, width: cell - 20, height: cell - 20)
    (i % 2 == 0 ? NSColor(srgbRed: 0xF3/255, green: 0xF1/255, blue: 0xEE/255, alpha: 1) : NSColor(white: 0.118, alpha: 1)).setFill()
    NSBezierPath(roundedRect: bg, xRadius: 16, yRadius: 16).fill()
    if let icon = NSImage(contentsOfFile: "Assets/Icon/Rocco/Difform-colori-\(id).svg") {
        icon.draw(in: bg.insetBy(dx: 20, dy: 20))
    }
    (l[0] as NSString).draw(at: NSPoint(x: x + 12, y: yTop - cell - 18), withAttributes: bold)
    (l[1] as NSString).draw(in: NSRect(x: x + 12, y: yTop - cell - labelH + 2, width: cell - 24, height: 44), withAttributes: small)
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
