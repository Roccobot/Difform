// One-off: the package symbol of the .difform document icon, as vectors if macOS writes it so,
// and as a large PNG to trace otherwise.
import AppKit
let size = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: nil)!
    .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 250, weight: .medium))!.size
print("box", size)
// 1. Plain symbol (no palette) into PDF.
var box = CGRect(x: 0, y: 0, width: 1024, height: 1024)
let c = CGContext(URL(fileURLWithPath: "refs/difform-box-plain.pdf") as CFURL, mediaBox: &box, nil)!
c.beginPDFPage(nil)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
let plain = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: nil)!
    .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 250, weight: .medium))!
plain.draw(in: CGRect(x: 512 - size.width / 2, y: 590 - size.height / 2, width: size.width, height: size.height))
NSGraphicsContext.restoreGraphicsState()
c.endPDFPage(); c.closePDF()
// 2. The same symbol at ten times the size, black on transparent, for tracing.
let big = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: nil)!
    .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 2500, weight: .medium))!
let bs = big.size
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bs.width), pixelsHigh: Int(bs.height), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = bs
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
big.draw(in: CGRect(origin: .zero, size: bs))
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "refs/difform-box-2500.png"))
print("big", bs)
