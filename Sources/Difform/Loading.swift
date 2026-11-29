import DifformCore
import ImageIO
import SwiftUI

/// Difform's glyph (two slanted lines and the D-shaped curve, as in the app icon), drawn one
/// stroke at a time over a faint copy of itself, over and over.
struct GlyphStrokes {
    /// The icon's geometry, in its 1024-point drawing.
    static let lineWidth: CGFloat = 88.992
    static let box = CGRect(x: 251, y: 227, width: 527, height: 570)

    static var line1: Path { Path { p in p.move(to: CGPoint(x: 448.872, y: 272.278)); p.addLine(to: CGPoint(x: 371.782, y: 751.722)) } }
    static var line2: Path { Path { p in p.move(to: CGPoint(x: 607.999, y: 272.278)); p.addLine(to: CGPoint(x: 530.909, y: 751.722)) } }
    /// The D: across the top, round the right on a half ellipse, back along the bottom.
    static var curve: Path {
        Path { p in
            p.move(to: CGPoint(x: 329.564, y: 343.139))
            p.addLine(to: CGPoint(x: 549.262, y: 343.139))
            let cx: CGFloat = 549.262, cy: CGFloat = 512, rx: CGFloat = 184.546, ry: CGFloat = 168.861
            for i in 1...64 {
                let a = -CGFloat.pi / 2 + CGFloat.pi * CGFloat(i) / 64
                p.addLine(to: CGPoint(x: cx + rx * cos(a), y: cy + ry * sin(a)))
            }
            p.addLine(to: CGPoint(x: 296.192, y: 680.861))
        }
    }
    static var all: [Path] { [line1, curve, line2] }
}

struct LoadingGlyph: View {
    var size: CGFloat = 84
    /// One cycle: the three strokes drawn in turn, a pause, then they fade.
    static let cycle: Double = 2.6

    var body: some View {
        TimelineView(.animation) { timeline in
            GlyphFrame(t: timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.cycle) / Self.cycle)
        }
        .frame(width: size, height: size * GlyphStrokes.box.height / GlyphStrokes.box.width)
        .accessibilityLabel(L("Comparing…"))
    }
}

/// One moment of the loading animation, `t` from 0 to 1 along the cycle.
struct GlyphFrame: View {
    let t: Double

    var body: some View {
            Canvas { context, canvasSize in
                let scale = canvasSize.width / GlyphStrokes.box.width
                context.translateBy(x: -GlyphStrokes.box.minX * scale, y: -GlyphStrokes.box.minY * scale
                                    + (canvasSize.height - GlyphStrokes.box.height * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                let style = StrokeStyle(lineWidth: GlyphStrokes.lineWidth, lineCap: .round, lineJoin: .round)
                // The whole glyph, faint, so the strokes have a track to follow.
                for path in GlyphStrokes.all {
                    context.stroke(path, with: .color(Theme.accent.opacity(0.16)), style: style)
                }
                // Strokes in turn over the first 70% of the cycle, held, then faded.
                let fade = t < 0.82 ? 1 : max(0, 1 - (t - 0.82) / 0.18)
                let spans: [(Double, Double)] = [(0, 0.2), (0.2, 0.5), (0.5, 0.7)]
                for (path, span) in zip(GlyphStrokes.all, spans) {
                    let done = min(1, max(0, (t - span.0) / (span.1 - span.0)))
                    guard done > 0 else { continue }
                    let eased = done < 0.5 ? 2 * done * done : 1 - pow(-2 * done + 2, 2) / 2
                    context.stroke(path.trimmedPath(from: 0, to: eased), with: .color(Theme.accent.opacity(fade)), style: style)
                }
            }
    }
}

/// `--loading-gif <folder>`: records the loading animation as loading-light.gif and
/// loading-dark.gif (30 frames a second, on the window's background), to look at it outside
/// the app.
@MainActor
enum LoadingRecorder {
    static func write(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let frames = Int(LoadingGlyph.cycle * 30)
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let url = folder.appendingPathComponent("loading-\(name).gif") as CFURL
            guard let gif = CGImageDestinationCreateWithURL(url, "com.compuserve.gif" as CFString, frames, nil) else { continue }
            CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
                for i in 0..<frames {
                    let view = GlyphFrame(t: Double(i) / Double(frames))
                        .frame(width: 84, height: 84 * GlyphStrokes.box.height / GlyphStrokes.box.width)
                        .padding(28)
                        .background(Theme.background)
                        .environment(\.colorScheme, name == "dark" ? .dark : .light)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 2
                    if let image = renderer.cgImage {
                        CGImageDestinationAddImage(gif, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / 30]] as CFDictionary)
                    }
                }
            }
            CGImageDestinationFinalize(gif)
        }
    }
}

/// What the window shows while a comparison is computed: the glyph, what has been done so far
/// (for folders) and Cancel.
struct LoadingView: View {
    @ObservedObject var model: ComparisonModel

    private var detail: String {
        guard let p = model.loadProgress else { return " " }
        let number = NumberFormatter.localizedString(from: NSNumber(value: p.listed), number: .decimal)
        if p.toCompare > 0 {
            let done = NumberFormatter.localizedString(from: NSNumber(value: p.compared), number: .decimal)
            let total = NumberFormatter.localizedString(from: NSNumber(value: p.toCompare), number: .decimal)
            return LF("%@ items listed · contents of %@ of %@ files compared", number, done, total)
        }
        return LF("%@ items listed", number)
    }

    var body: some View {
        VStack(spacing: 18) {
            LoadingGlyph()
            VStack(spacing: 4) {
                Text(L("Comparing…")).font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text)
                Text(detail).font(.system(size: 12).monospacedDigit()).foregroundStyle(Theme.secondaryText)
            }
            Button(L("Cancel")) { model.cancelLoading() }
                .buttonStyle(.app)
                .keyboardShortcut(.cancelAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
