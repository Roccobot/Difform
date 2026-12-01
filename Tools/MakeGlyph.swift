// Draws the icon's glyph (Assets/Icon/Difform.icon/Assets/glyph.png, 2048 px, transparent) with
// Core Graphics from the shapes of the owner's Assets/Icon/Difform-app-v3-intreccio.svg, keeping
// its interlace: in the upper half line 2 passes over the curve and line 1 under it, in the
// lower half the other way round. The shapes are one translucent layer, so a crossing has the
// same color as the rest, with no seam; what is on top is told by the shadows, blurred in full
// (an SVG renderer clipped them to the shapes' boxes): each falls only where neither its own
// shape nor a shape above it is, so it darkens the shapes below.
//   swift Tools/MakeGlyph.swift Assets/Icon/Difform-app-v3-intreccio.svg Assets/Icon/Difform.icon/Assets/glyph.png
// With a folder as third argument it also writes the glyph's parts for the About panel's icon
// introduction (Tools/MakeIntroLayers.swift): shapes.png, the shapes alone, and shadow-line1.png,
// shadow-curve.png and shadow-line2.png, the shapes with only the shadows that stroke casts.
import AppKit

let args = CommandLine.arguments
let svg = try! String(contentsOfFile: args[1], encoding: .utf8)
let side = 2048, scale: CGFloat = 2

func numbers(_ pattern: String) -> [[CGFloat]] {
    let re = try! NSRegularExpression(pattern: pattern)
    return re.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).map { m in
        (1..<m.numberOfRanges).map { CGFloat(Double(svg[Range(m.range(at: $0), in: svg)!])!) }
    }
}
// The two lines (their first appearance in the file) and the curve's points.
var seen = Set<[CGFloat]>()
let lines = numbers(#"<line [^>]*? x1="([\d.]+)" y1="([\d.]+)" x2="([\d.]+)" y2="([\d.]+)""#).filter { seen.insert($0).inserted }
let pointsText = svg.range(of: #"points="[^"]+""#, options: .regularExpression).map { String(svg[$0]) }!
let curvePoints = pointsText.dropFirst("points=\"".count).dropLast().split(separator: " ").map { pair -> CGPoint in
    let v = pair.split(separator: ",").map { CGFloat(Double($0)!) }
    return CGPoint(x: v[0], y: v[1])
}

let width: CGFloat = 88.992
func stroked(_ path: CGPath) -> CGPath {
    path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
}
let lineShapes: [CGPath] = lines.map { l in
    let p = CGMutablePath(); p.move(to: CGPoint(x: l[0], y: l[1])); p.addLine(to: CGPoint(x: l[2], y: l[3])); return stroked(p)
}
let curveShape: CGPath = { let p = CGMutablePath(); p.addLines(between: curvePoints); return stroked(p) }()

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func context() -> CGContext {
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // The SVG's coordinates: y downwards, 1024 units across.
    c.translateBy(x: 0, y: CGFloat(side)); c.scaleBy(x: scale, y: -scale)
    return c
}

/// A clip mask that lets paint through everywhere except under `shapes`.
func outside(_ shapes: [CGPath]) -> CGImage {
    let gray = CGColorSpaceCreateDeviceGray()
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: gray, bitmapInfo: 0)!
    c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: side, height: side))
    c.translateBy(x: 0, y: CGFloat(side)); c.scaleBy(x: scale, y: -scale)
    c.setFillColor(gray: 0, alpha: 1)
    for s in shapes { c.addPath(s) }
    c.fillPath(using: .winding)
    return c.makeImage()!
}

let shadowColor = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.3)
let away: CGFloat = 4096   // shapes drawn this far off the canvas so only their shadow lands on it
/// Draws only the shadow of `shapes`, kept to `region` and to where `mask` lets it through.
func shadow(of shapes: [CGPath], in c: CGContext, mask: CGImage, region: CGRect) {
    c.saveGState()
    c.clip(to: region)
    // The mask is in device pixels: clip with the CTM reset.
    let ctm = c.ctm
    c.concatenate(ctm.inverted())
    c.clip(to: CGRect(x: 0, y: 0, width: side, height: side), mask: mask)
    c.concatenate(ctm)
    // Offset 6.61 right and down, blur of standard deviation 9.443 (Core Graphics' blur is about
    // twice the deviation), both in device pixels.
    c.setShadow(offset: CGSize(width: -away * scale + 6.61 * scale, height: -6.61 * scale), blur: 2 * 9.443 * scale, color: shadowColor)
    c.translateBy(x: away, y: 0)
    c.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    for s in shapes { c.addPath(s) }
    c.fillPath(using: .winding)
    c.endTransparencyLayer()
    c.restoreGState()
}

/// The glyph, with the shadows of the strokes that `casts` lets through.
func glyph(casts: (CGPath) -> Bool) -> CGImage {
    let c = context()
    // 1. The shapes as one layer at 85%: crossings have the same color as the rest.
    c.saveGState()
    c.setAlpha(0.85)
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    c.setFillColor(CGColor(srgbRed: 0xF2 / 255.0, green: 0xFA / 255.0, blue: 0xF8 / 255.0, alpha: 1))
    c.addPath(curveShape); for s in lineShapes { c.addPath(s) }
    c.fillPath(using: .winding)
    c.endTransparencyLayer()
    c.restoreGState()
    // 2. Each half's shadows, from the bottom of its stack to the top. The halves meet at y 512,
    // where no line touches the curve.
    let upper = CGRect(x: 0, y: 0, width: 1024, height: 512), lower = CGRect(x: 0, y: 512, width: 1024, height: 512)
    for (region, stack) in [(upper, [lineShapes[0], curveShape, lineShapes[1]]),
                            (lower, [lineShapes[1], curveShape, lineShapes[0]])] {
        for i in stack.indices where casts(stack[i]) {
            shadow(of: [stack[i]], in: c, mask: outside(Array(stack[i...])), region: region)
        }
    }
    return c.makeImage()!
}

func write(_ image: CGImage, to path: String) {
    let rep = NSBitmapImageRep(cgImage: image)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("Wrote \(path)")
}

write(glyph { _ in true }, to: args[2])
if args.count > 3 {
    let folder = args[3]
    try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    write(glyph { _ in false }, to: folder + "/shapes.png")
    for (name, stroke) in [("line1", lineShapes[0]), ("curve", curveShape), ("line2", lineShapes[1])] {
        write(glyph { $0 === stroke }, to: folder + "/shadow-\(name).png")
    }
}
