// Draws the layers of the About panel's icon introduction (IconIntro.swift) as Icon Composer
// draws the icon: the base alone (the icon without its glyph group), the glyph's shapes alone,
// and the shadow each stroke casts, so in the introduction a crossing and its shadows arrive
// with the stroke that makes them. The parts come from Tools/MakeGlyph.swift (its third argument).
// Icon Composer can't draw a glyph on nothing, so each part is drawn twice, on a solid white and
// a solid black fill, and taken apart: where the two differ the glyph lets the fill through, which
// gives its opacity, and on black what remains is its color. Laid back together, the parts must
// give back the real icon; if Icon Composer ever draws them otherwise, the tool stops instead of
// writing layers that don't match.
//   swift Tools/MakeIntroLayers.swift <ictool> Assets/Icon/Difform.icon <parts folder> <output folder>
// writes intro-base.png, intro-shapes.png and intro-shadow-<stroke>.png, 1024 px, edge to edge
// like Icon Composer's export.
// Author: Rocco Casadei, a.k.a. Roccobot
import CoreGraphics
import Foundation
import ImageIO

let args = CommandLine.arguments
let ictool = args[1], icon = URL(fileURLWithPath: args[2])
let parts = URL(fileURLWithPath: args[3]), output = URL(fileURLWithPath: args[4])
let strokes = ["line1", "curve", "line2"]
let work = FileManager.default.temporaryDirectory.appendingPathComponent("difform-intro-\(ProcessInfo.processInfo.processIdentifier)")
try? FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: work) }

/// Renders a copy of the icon whose icon.json `change` rewrote, with `glyph` as its glyph image.
func render(_ name: String, glyph: URL? = nil, _ change: (inout [String: Any]) -> Void = { _ in }) -> Pixels {
    let copy = work.appendingPathComponent("\(name).icon")
    try? FileManager.default.removeItem(at: copy)
    try! FileManager.default.copyItem(at: icon, to: copy)
    if let glyph {
        let target = copy.appendingPathComponent("Assets/glyph.png")
        try! FileManager.default.removeItem(at: target)
        try! FileManager.default.copyItem(at: glyph, to: target)
    }
    let jsonURL = copy.appendingPathComponent("icon.json")
    var json = try! JSONSerialization.jsonObject(with: Data(contentsOf: jsonURL)) as! [String: Any]
    change(&json)
    try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]).write(to: jsonURL)
    let png = work.appendingPathComponent("\(name).png")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: ictool)
    process.arguments = [copy.path, "--export-image", "--output-file", png.path, "--platform", "macOS",
                         "--rendition", "Default", "--width", "1024", "--height", "1024", "--scale", "1"]
    process.standardOutput = FileHandle.nullDevice
    try! process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { fatalError("ictool failed on \(name)") }
    return Pixels(png)
}

func solid(_ v: String) -> (inout [String: Any]) -> Void {
    { json in
        json["fill-specializations"] = nil
        json["fill"] = ["solid": "extended-srgb:\(v),\(v),\(v),1.00000"]
    }
}

/// Premultiplied RGBA, 0...1.
struct Pixels {
    let image: CGImage
    var values: [Double]
    init(_ url: URL) {
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
        image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8,
                                bytesPerRow: image.width * 4, space: image.colorSpace!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        values = bytes.map { Double($0) / 255 }
    }

    init(like other: Pixels) {
        image = other.image
        values = [Double](repeating: 0, count: other.values.count)
    }

    func write(_ url: URL) {
        var bytes = values.map { UInt8((min(1, max(0, $0)) * 255).rounded()) }
        let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8,
                                bytesPerRow: image.width * 4, space: image.colorSpace!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        guard CGImageDestinationFinalize(destination) else { fatalError("can't write \(url.path)") }
    }
}

let side = 1024
// The glyph lies in the middle; outside it the base's rim lights up differently on each fill,
// which would read as glyph.
let columns = 130...910, rows = 110...914
func inGlyph(_ i: Int) -> Bool { columns.contains(i % side) && rows.contains(i / side) }

/// The glyph image `glyph` as Icon Composer draws it, alone.
func glyphLayer(_ name: String, _ glyph: URL) -> Pixels {
    let white = render("\(name)-white", glyph: glyph, solid("1.00000"))
    let black = render("\(name)-black", glyph: glyph, solid("0.00000"))
    var layer = Pixels(like: black)
    for i in 0..<(side * side) where inGlyph(i) && white.values[i * 4 + 3] == 1 {
        let o = i * 4
        let through = (0..<3).reduce(0.0) { $0 + white.values[o + $1] - black.values[o + $1] } / 3
        let alpha = min(1, max(0, 1 - through))
        for c in 0..<3 { layer.values[o + c] = min(black.values[o + c], alpha) }
        layer.values[o + 3] = alpha
    }
    return layer
}

/// `top` laid over `under`.
func over(_ top: Pixels, _ under: Pixels) -> Pixels {
    var result = under
    for i in stride(from: 0, to: top.values.count, by: 4) {
        let a = top.values[i + 3]
        for c in 0..<4 { result.values[i + c] = top.values[i + c] + (1 - a) * under.values[i + c] }
    }
    return result
}

func worst(_ a: Pixels, _ b: Pixels) -> Int {
    var worst = 0.0
    for i in 0..<(side * side) where a.values[i * 4 + 3] > 0 || b.values[i * 4 + 3] > 0 {
        for c in 0..<3 { worst = max(worst, abs(a.values[i * 4 + c] - b.values[i * 4 + c])) }
    }
    return Int((worst * 255).rounded())
}

let full = render("full")
let base = render("base") { $0["groups"] = [] as [Any] }
let shapes = glyphLayer("shapes", parts.appendingPathComponent("shapes.png"))
// A stroke's shadow is what its part adds to the shapes: the part is the shadow laid over them.
var shadows: [Pixels] = []
for stroke in strokes {
    let part = glyphLayer(stroke, parts.appendingPathComponent("shadow-\(stroke).png"))
    var shadow = Pixels(like: part)
    for i in 0..<(side * side) {
        let o = i * 4, under = shapes.values[o + 3]
        let a: Double
        if under > 0.5 {
            // On the shapes the shadow darkens them: how much, from the color, which is finer
            // than the opacity there.
            let ratio = (0..<3).reduce(0.0) { sum, c in
                sum + (shapes.values[o + c] > 0 ? part.values[o + c] / shapes.values[o + c] : 1)
            } / 3
            a = min(1, max(0, 1 - ratio))
        } else {
            a = min(1, max(0, (part.values[o + 3] - under) / (1 - under)))
        }
        for c in 0..<3 { shadow.values[o + c] = min(a, max(0, part.values[o + c] - (1 - a) * shapes.values[o + c])) }
        shadow.values[o + 3] = a
    }
    shadows.append(shadow)
}
let glyph = shadows.reduce(shapes) { over($1, $0) }
// Measured on the first drawing: 12 levels out of 255 at the worst pixel of the icon.
let againstIcon = worst(over(glyph, base), full)
guard againstIcon <= 16 else { fatalError("the layers give back the icon only within \(againstIcon) levels") }
try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
base.write(output.appendingPathComponent("intro-base.png"))
shapes.write(output.appendingPathComponent("intro-shapes.png"))
for (stroke, shadow) in zip(strokes, shadows) {
    shadow.write(output.appendingPathComponent("intro-shadow-\(stroke).png"))
}
print("intro layers written, within \(againstIcon) levels of the icon")
