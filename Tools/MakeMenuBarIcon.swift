// Draws the menu bar icon (Resources/MenuBarIcon.pdf) from the mono glyph
// (Assets/Icon/Difform-glyph-mono.svg): the two lines and the curve, stroked as in the SVG and
// merged into one solid shape with no overlaps, so the template image macOS tints has the same
// opacity everywhere and reads clearly at menu bar size. It also writes the merged shape as an
// SVG (Assets/Icon/Difform-menubar.svg), to look at and edit.
//   swift Tools/MakeMenuBarIcon.swift Assets/Icon/Difform-glyph-mono.svg Resources/MenuBarIcon.pdf Assets/Icon/Difform-menubar.svg
// Author: Rocco Casadei, a.k.a. Roccobot
import AppKit

let args = CommandLine.arguments
let svg = try! String(contentsOfFile: args[1], encoding: .utf8)

func numbers(_ pattern: String) -> [[CGFloat]] {
    let re = try! NSRegularExpression(pattern: pattern)
    return re.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).map { m in
        (1..<m.numberOfRanges).map { CGFloat(Double(svg[Range(m.range(at: $0), in: svg)!])!) }
    }
}
let width = numbers(#"stroke-width="([\d.]+)""#)[0][0]
let lines = numbers(#"<line [^>]*?x1="([\d.]+)" y1="([\d.]+)" x2="([\d.]+)" y2="([\d.]+)""#)
let pointsText = svg.range(of: #"points="[^"]+""#, options: .regularExpression).map { String(svg[$0]) }!
let curvePoints = pointsText.dropFirst("points=\"".count).dropLast().split(separator: " ").map { pair -> CGPoint in
    let v = pair.split(separator: ",").map { CGFloat(Double($0)!) }
    return CGPoint(x: v[0], y: v[1])
}

func stroked(_ path: CGPath) -> CGPath {
    path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
}
var shapes: [CGPath] = lines.map { l in
    let p = CGMutablePath(); p.move(to: CGPoint(x: l[0], y: l[1])); p.addLine(to: CGPoint(x: l[2], y: l[3])); return stroked(p)
}
shapes.append({ let p = CGMutablePath(); p.addLines(between: curvePoints); return stroked(p) }())
// One outline: where the strokes cross there is a single layer of paint, never two.
let glyph = shapes.dropFirst().reduce(shapes[0]) { $0.union($1, using: .winding) }
let box = glyph.boundingBoxOfPath

// The PDF: the glyph 16 points tall, centered on an 18-point square, the size of a menu bar icon.
let side: CGFloat = 18, height: CGFloat = 16
let scale = height / box.height
var media = CGRect(x: 0, y: 0, width: side, height: side)
let pdf = CGContext(URL(fileURLWithPath: args[2]) as CFURL, mediaBox: &media, nil)!
pdf.beginPDFPage(nil)
// The SVG's y goes down, the PDF's up.
pdf.translateBy(x: side / 2, y: side / 2)
pdf.scaleBy(x: scale, y: -scale)
pdf.translateBy(x: -box.midX, y: -box.midY)
pdf.addPath(glyph)
pdf.setFillColor(CGColor(gray: 0, alpha: 1))
pdf.fillPath(using: .winding)
pdf.endPDFPage()
pdf.closePDF()

// The SVG: the same outline, in the glyph's 1024-unit square.
var d = ""
func n(_ v: CGFloat) -> String { String(format: "%.2f", v) }
glyph.applyWithBlock { element in
    let p = element.pointee.points
    switch element.pointee.type {
    case .moveToPoint: d += "M\(n(p[0].x)) \(n(p[0].y))"
    case .addLineToPoint: d += "L\(n(p[0].x)) \(n(p[0].y))"
    case .addQuadCurveToPoint: d += "Q\(n(p[0].x)) \(n(p[0].y)) \(n(p[1].x)) \(n(p[1].y))"
    case .addCurveToPoint: d += "C\(n(p[0].x)) \(n(p[0].y)) \(n(p[1].x)) \(n(p[1].y)) \(n(p[2].x)) \(n(p[2].y))"
    case .closeSubpath: d += "Z"
    @unknown default: break
    }
}
let out = """
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>Difform glyph for the menu bar: one solid shape, made by Tools/MakeMenuBarIcon.swift</title>
  <path d="\(d)" fill="#000000"/>
</svg>

"""
try! out.write(toFile: args[3], atomically: true, encoding: .utf8)
print("box \(box), scale \(scale)")
