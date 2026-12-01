// One-off: draws in PDF, at the coordinates of Tools/MakeDocIcons.swift, the parts of the document
// icons that are not written as shapes there: the extension's text and the package symbol.
import AppKit
let ink = NSColor(srgbRed: 0xF2 / 255.0, green: 0xFA / 255.0, blue: 0xF8 / 255.0, alpha: 1)
let page = CGRect(x: 196, y: 92, width: 632, height: 840)
func pdf(_ name: String, _ body: (CGContext) -> Void) {
    var box = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    let c = CGContext(URL(fileURLWithPath: "refs/\(name).pdf") as CFURL, mediaBox: &box, nil)!
    c.beginPDFPage(nil)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    body(c)
    NSGraphicsContext.restoreGraphicsState()
    c.endPDFPage(); c.closePDF()
}
func label(_ s: String) {
    let font = NSFont.systemFont(ofSize: s.count > 4 ? 92 : 108, weight: .bold)
    let text = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: ink, .kern: 2])
    let size = text.size()
    text.draw(at: CGPoint(x: page.midX - size.width / 2, y: page.minY + 92))
    print(s, font.fontName, size)
}
pdf("dre-text") { _ in label("DRE") }
pdf("difform-text") { _ in label("DIFFORM") }
pdf("difform-box") { _ in
    let config = NSImage.SymbolConfiguration(pointSize: 250, weight: .medium).applying(.init(paletteColors: [ink]))
    let symbol = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    let s = symbol.size
    symbol.draw(in: CGRect(x: 512 - s.width / 2, y: 590 - s.height / 2, width: s.width, height: s.height))
    print("box", s)
}
