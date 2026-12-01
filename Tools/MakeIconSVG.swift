// Writes a vector copy of one look of the app icon (Assets/Icon/Difform-icon-<look>.svg) from Icon
// Composer's render of Assets/Icon/Difform.icon (ictool, 1024 px): the tile's outline is traced
// where the render is half opaque, its fill is the vertical gradient read from a strip of the tile
// that the glyph and the rim don't touch, and the Liquid Glass rim is copied from the render as
// rings 1 px deep, each cut into short sectors of one color (only where it differs from the
// gradient). The glyph is the interlaced one of Difform-glyph-interlaced.svg, taken from the
// template (the look's current SVG) with its color read from the render and the shadow opacity
// given on the command line (fit by comparing the result with the render).
//   swift -O Tools/MakeIconSVG.swift <render.png> <template.svg> <output.svg> <title> <shadow opacity>
// The render is read in sRGB (Icon Composer writes some looks in Display P3).
// Author: Rocco Casadei, a.k.a. Roccobot
import CoreGraphics
import Foundation
import ImageIO

let args = CommandLine.arguments
let renderPath = args[1], templatePath = args[2], outputPath = args[3], title = args[4]
let shadowOpacity = Double(args[5])!
let size = 1024

// MARK: The render, in sRGB, unpremultiplied

let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: renderPath) as CFURL, nil)!
let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
var premultiplied = [UInt8](repeating: 0, count: size * size * 4)
let context = CGContext(data: &premultiplied, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))

/// Red, green, blue (0-255, unpremultiplied) and alpha (0-1) of a pixel; row 0 is the top.
func pixel(_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double, a: Double) {
    let i = (y * size + x) * 4
    let a = Double(premultiplied[i + 3]) / 255
    guard a > 0 else { return (0, 0, 0, 0) }
    return (Double(premultiplied[i]) / a, Double(premultiplied[i + 1]) / a, Double(premultiplied[i + 2]) / a, a)
}

func alpha(at x: Double, _ y: Double) -> Double {
    let x0 = Int(floor(x - 0.5)), y0 = Int(floor(y - 0.5))
    let fx = x - 0.5 - Double(x0), fy = y - 0.5 - Double(y0)
    func a(_ x: Int, _ y: Int) -> Double {
        guard x >= 0, y >= 0, x < size, y < size else { return 0 }
        return Double(premultiplied[(y * size + x) * 4 + 3]) / 255
    }
    return (a(x0, y0) * (1 - fx) + a(x0 + 1, y0) * fx) * (1 - fy) + (a(x0, y0 + 1) * (1 - fx) + a(x0 + 1, y0 + 1) * fx) * fy
}

func hex(_ c: (Double, Double, Double)) -> String {
    func q(_ v: Double) -> Int { max(0, min(255, Int(v.rounded()))) }
    return String(format: "#%02x%02x%02x", q(c.0), q(c.1), q(c.2))
}

// MARK: The tile's outline: where the render is half opaque, along rays from the center

let center = 512.0
let rays = 2048
var radius = [Double](repeating: 0, count: rays)
for k in 0..<rays {
    let t = Double(k) / Double(rays) * 2 * .pi
    var r = 380.0
    while r < 740, alpha(at: center + r * cos(t), center + r * sin(t)) >= 0.5 { r += 0.25 }
    // Back to the crossing, linearly between the last two steps.
    let inner = alpha(at: center + (r - 0.25) * cos(t), center + (r - 0.25) * sin(t))
    let outer = alpha(at: center + r * cos(t), center + r * sin(t))
    radius[k] = inner == outer ? r : r - 0.25 + 0.25 * (inner - 0.5) / (inner - outer)
}

func point(_ t: Double, _ inset: Double) -> (Double, Double) {
    let k = t / (2 * .pi) * Double(rays)
    let i = Int(floor(k)) % rays, f = k - floor(k)
    let r = radius[i] * (1 - f) + radius[(i + 1) % rays] * f - inset
    return (center + r * cos(t), center + r * sin(t))
}

/// Ramer-Douglas-Peucker: keeps the points a straight line between the kept ones would pass
/// farther than `tolerance` from.
func simplify(_ points: [(Double, Double)], _ tolerance: Double) -> [(Double, Double)] {
    guard points.count > 2 else { return points }
    let a = points[0], b = points[points.count - 1]
    let dx = b.0 - a.0, dy = b.1 - a.1
    let length = max(1e-9, (dx * dx + dy * dy).squareRoot())
    var worst = 0.0, index = 0
    for i in 1..<(points.count - 1) {
        let p = points[i]
        let distance = abs((p.0 - a.0) * dy - (p.1 - a.1) * dx) / length
        if distance > worst { worst = distance; index = i }
    }
    guard worst > tolerance else { return [a, b] }
    return simplify(Array(points[...index]), tolerance).dropLast() + simplify(Array(points[index...]), tolerance)
}

let outline = simplify((0..<rays).map { point(Double($0) / Double(rays) * 2 * .pi, 0) }, 0.05)
let tilePath = "M" + outline.map { String(format: "%.2f %.2f", $0.0, $0.1) }.joined(separator: " L") + "Z"

// MARK: The gradient, from a strip left of the glyph and its shadow, away from the rim

let rimDepth = 16
func depth(_ x: Int, _ y: Int) -> Double {
    let dx = Double(x) + 0.5 - center, dy = Double(y) + 0.5 - center
    var t = atan2(dy, dx); if t < 0 { t += 2 * .pi }
    let edge = point(t, 0)
    let r = ((edge.0 - center) * (edge.0 - center) + (edge.1 - center) * (edge.1 - center)).squareRoot()
    return r - (dx * dx + dy * dy).squareRoot()
}
var rows = [(Double, Double, Double)?](repeating: nil, count: size)
for y in 0..<size {
    var sum = (0.0, 0.0, 0.0), n = 0.0
    for x in 100...150 where depth(x, y) > Double(rimDepth + 8) {
        let p = pixel(x, y); sum.0 += p.r; sum.1 += p.g; sum.2 += p.b; n += 1
    }
    if n > 0 { rows[y] = (sum.0 / n, sum.1 / n, sum.2 / n) }
}
let known = rows.indices.filter { rows[$0] != nil }
func gradientRow(_ y: Int) -> (Double, Double, Double) {
    if let c = rows[y] { return c }
    // Above and below the strip: the slope of the nearest 40 rows, carried on.
    let first = known.first!, last = known.last!
    let (a, b) = y < first ? (first, first + 40) : (last - 40, last)
    let ca = rows[a]!, cb = rows[b]!
    let f = Double(y - a) / Double(b - a)
    return (ca.0 + (cb.0 - ca.0) * f, ca.1 + (cb.1 - ca.1) * f, ca.2 + (cb.2 - ca.2) * f)
}
let stops = stride(from: 0, through: size, by: 64).map { y -> String in
    let around = (max(0, y - 6)...min(size - 1, y + 6)).map(gradientRow)
    let c = around.reduce((0.0, 0.0, 0.0)) { ($0.0 + $1.0, $0.1 + $1.1, $0.2 + $1.2) }
    let n = Double(around.count)
    return String(format: "<stop offset=\"%.4f\" stop-color=\"%@\"/>", Double(y) / Double(size), hex((c.0 / n, c.1 / n, c.2 / n)))
}

// MARK: The rim: rings 1 px deep, sectors about 5 px long, one color each (neighbors that differ
// by 1.5 levels at most are joined)

let sectors = 760
var cells = [[(Double, Double, Double, Double)]](repeating: [(Double, Double, Double, Double)](repeating: (0, 0, 0, 0), count: sectors), count: rimDepth)
for y in 0..<size {
    for x in 0..<size {
        let p = pixel(x, y)
        guard p.a > 0 else { continue }
        let d = depth(x, y)
        guard d > -1, d < Double(rimDepth) else { continue }
        let ring = max(0, Int(floor(d)))
        var t = atan2(Double(y) + 0.5 - center, Double(x) + 0.5 - center); if t < 0 { t += 2 * .pi }
        let s = min(sectors - 1, Int(t / (2 * .pi) * Double(sectors)))
        var c = cells[ring][s]
        c.0 += p.r * p.a; c.1 += p.g * p.a; c.2 += p.b * p.a; c.3 += p.a
        cells[ring][s] = c
    }
}
var rim: [String] = []
for ring in 0..<rimDepth {
    var colors = [(Double, Double, Double)?](repeating: nil, count: sectors)
    for s in 0..<sectors {
        let c = cells[ring][s]
        guard c.3 > 0 else { continue }
        let color = (c.0 / c.3, c.1 / c.3, c.2 / c.3)
        let t = (Double(s) + 0.5) / Double(sectors) * 2 * .pi
        let y = Int(point(t, Double(ring) + 0.5).1.rounded())
        let g = gradientRow(max(0, min(size - 1, y)))
        if max(abs(color.0 - g.0), abs(color.1 - g.1), abs(color.2 - g.2)) > 1 { colors[s] = color }
    }
    var s = 0
    while s < sectors {
        guard let first = colors[s] else { s += 1; continue }
        // A run of sectors within 1.5 levels of its first one is one sector, in their mean color.
        var e = s, total = first
        while e + 1 < sectors, let next = colors[e + 1],
              max(abs(next.0 - first.0), abs(next.1 - first.1), abs(next.2 - first.2)) <= 1.5 {
            e += 1; total = (total.0 + next.0, total.1 + next.1, total.2 + next.2)
        }
        let n = Double(e - s + 1)
        let color = hex((total.0 / n, total.1 / n, total.2 / n))
        // The outer ring reaches past the outline, so the tile's clip makes its edge.
        let outer = ring == 0 ? -3.0 : Double(ring), inner = Double(ring + 1)
        var points: [(Double, Double)] = []
        for k in s...(e + 1) { points.append(point(Double(k) / Double(sectors) * 2 * .pi, outer)) }
        for k in stride(from: e + 1, through: s, by: -1) { points.append(point(Double(k) / Double(sectors) * 2 * .pi, inner)) }
        rim.append("    <path fill=\"\(color)\" d=\"M" + points.map { String(format: "%.1f %.1f", $0.0, $0.1) }.joined(separator: " L") + "Z\"/>")
        s = e + 1
    }
}

// MARK: The glyph: the template's, with its color read from the render

let template = try! String(contentsOfFile: templatePath, encoding: .utf8)
func section(_ pattern: String) -> String {
    let regex = try! NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators])
    let match = regex.firstMatch(in: template, range: NSRange(template.startIndex..., in: template))!
    return String(template[Range(match.range, in: template)!])
}
var glyphDefs = section(##"<defs><line id="line-1".*?</defs>"##)
var glyph = section(##"<g id="glyph".*?</g></g>\n</svg>"##).replacingOccurrences(of: "\n</svg>", with: "")
glyphDefs = glyphDefs.replacingOccurrences(of: #"flood-opacity="[\d.]+""#, with: "flood-opacity=\"\(shadowOpacity)\"", options: .regularExpression)
// The stroke color and opacity: on the two slanted lines, between the bars, away from crossings
// and shadows, the render is the glyph's color at its opacity over the gradient. Points at
// different heights see different gradient colors, so a straight line through (gradient, render)
// gives both: its slope is 1 - opacity, its intercept opacity x color.
let scale = 1.24272
var samples: [(p: (Double, Double, Double), b: (Double, Double, Double))] = []
for (x1, y1, x2, y2) in [(448.872, 272.278, 371.782, 751.722), (607.999, 272.278, 530.909, 751.722)] {
    for step in 0...80 {
        let f = 0.28 + 0.44 * Double(step) / 80
        let gx = x1 + (x2 - x1) * f, gy = y1 + (y2 - y1) * f
        let x = Int((512 + (gx - 512) * scale).rounded()), y = Int((512 + (gy - 512) * scale).rounded())
        for dx in -8...8 {
            let p = pixel(x + dx, y)
            samples.append(((p.r, p.g, p.b), gradientRow(y)))
        }
    }
}
func fit(_ channel: (( Double, Double, Double)) -> Double) -> (slope: Double, intercept: Double) {
    let n = Double(samples.count)
    let mb = samples.map { channel($0.b) }.reduce(0, +) / n, mp = samples.map { channel($0.p) }.reduce(0, +) / n
    var sxy = 0.0, sxx = 0.0
    for s in samples { let db = channel(s.b) - mb; sxy += db * (channel(s.p) - mp); sxx += db * db }
    let slope = sxx > 0 ? sxy / sxx : 0.15
    return (slope, mp - slope * mb)
}
let fits = [fit { $0.0 }, fit { $0.1 }, fit { $0.2 }]
var opacity = min(1, max(0.5, 1 - fits.map(\.slope).reduce(0, +) / 3))
let count = Double(samples.count)
let meanB = (0..<3).map { c in samples.map { [$0.b.0, $0.b.1, $0.b.2][c] }.reduce(0, +) / count }
let meanP = (0..<3).map { c in samples.map { [$0.p.0, $0.p.1, $0.p.2][c] }.reduce(0, +) / count }
// Where the gradient behind the lines hardly changes (the tinted looks), the slope says little:
// the opacity is then raised to the least one that gives a color that exists.
for c in 0..<3 {
    if meanP[c] > meanB[c] + 0.5 { opacity = max(opacity, (meanP[c] - meanB[c]) / (255 - meanB[c])) }
    if meanP[c] < meanB[c] - 0.5 { opacity = max(opacity, (meanB[c] - meanP[c]) / meanB[c]) }
}
opacity = min(1, opacity)
let color = (0..<3).map { (meanP[$0] - (1 - opacity) * meanB[$0]) / opacity }
let strokeColor = hex((color[0], color[1], color[2]))
let strokeOpacity = String(format: "%.3f", opacity)
glyph = glyph.replacingOccurrences(of: ##"<g opacity="[\d.]+"><use href="#line-1" stroke="#\w+"/><use href="#curve" stroke="#\w+"/><use href="#line-2" stroke="#\w+"/></g>"##,
                                   with: "<g opacity=\"\(strokeOpacity)\"><use href=\"#line-1\" stroke=\"\(strokeColor)\"/><use href=\"#curve\" stroke=\"\(strokeColor)\"/><use href=\"#line-2\" stroke=\"\(strokeColor)\"/></g>",
                                   options: .regularExpression)

// MARK: The file

let svg = """
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>\(title)</title>
  <!-- Vector copy of one look of Assets/Icon/Difform.icon as Icon Composer renders it (ictool, 1024 px,
       macOS 27 design), written by Tools/MakeIconSVG.swift: the tile is traced from the render, its
       gradient and the rim of light are read from it, and the glyph is the one of
       Difform-glyph-interlaced.svg, scaled by 0.62136 x 2 around the center. Author: Rocco Casadei, a.k.a. Roccobot. -->
  <defs>
    <linearGradient id="tile-fill" x1="0" y1="0" x2="0" y2="1024" gradientUnits="userSpaceOnUse">\(stops.joined())</linearGradient>
    <path id="tile" d="\(tilePath)"/>
    <clipPath id="tile-clip"><use href="#tile"/></clipPath>
  </defs>
  \(glyphDefs)
  <use href="#tile" fill="url(#tile-fill)"/>
  <!-- The Liquid Glass rim, read from the render: rings 1 px deep along the edge, each cut into
       sectors of one color. -->
  <g clip-path="url(#tile-clip)">
\(rim.joined(separator: "\n"))
  </g>
  \(glyph)
</svg>

"""
try! svg.write(toFile: outputPath, atomically: true, encoding: .utf8)
print("\(outputPath): \(outline.count) outline points, \(rim.count) rim paths, glyph \(strokeColor) at \(strokeOpacity)")
