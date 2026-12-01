import AppKit
import SwiftUI

/// The icon at the top of the About panel, introduced once each time the panel appears: the
/// icon's own glyph drawn one stroke at a time as in the loading animation, each interlace shadow
/// arriving with the stroke that casts it, a little bigger than on the icon, while the base comes
/// in under it, blurred at first and sharp just before the end; then the glyph comes down onto
/// it, slowing to a stop exactly in place, where the real icon takes over and stays still. With
/// Reduce Motion on, or without the layers, the real icon shows at once.
/// Author: Rocco Casadei, a.k.a. Roccobot
struct IconIntro: View {
    var size: CGFloat = 112
    /// The introduction plays 1.3 times faster than its frames are timed (Bivio-01, the owner's
    /// request on the 1.4.0 round).
    static let speed = 1.3
    /// The glyph is in place at this second, and the animation stops.
    static let duration: Double = IconIntroFrame.end / speed

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var layers = Credits.introLayers()
    @State private var start = Date()
    @State private var finished = false

    var body: some View {
        Group {
            if let layers, !reduceMotion, !finished {
                TimelineView(.animation) { timeline in
                    IconIntroFrame(t: timeline.date.timeIntervalSince(start) * Self.speed, dark: colorScheme == .dark, layers: layers)
                }
            } else {
                IconIntroFrame.icon
            }
        }
        .frame(width: size, height: size)
        .task {
            try? await Task.sleep(for: .seconds(Self.duration))
            finished = true
        }
    }
}

/// The layers of the introduction, as Icon Composer draws the icon and placed like it
/// (Tools/MakeIntroLayers.swift): laid together they are the real icon.
struct IntroLayers {
    let base: NSImage
    /// The glyph's shapes, without shadows: a crossing has the same color as the rest.
    let shapes: NSImage
    /// The shadow each stroke casts, in the order of `GlyphStrokes.all`.
    let shadows: [NSImage]
}

/// One moment of the introduction, `t` seconds from its start (it may be past the end).
struct IconIntroFrame: View {
    let t: Double
    let dark: Bool
    let layers: IntroLayers

    /// The strokes keep the loading animation's timing: line 1, the curve, line 2.
    static let strokes: [(Double, Double)] = [(0, 0.52), (0.52, 1.3), (1.3, 1.82)]
    /// The faint track under the strokes fades once the glyph is whole.
    static let trackEnd = 2.3
    /// The glyph lands on the base, and the real icon takes over.
    static let end = 3.1
    /// The glyph starts a little bigger and comes down onto the base in one movement, from the
    /// moment it appears to the end, slowing until it settles in place (the owner's request of
    /// 2026-12-01: before, it waited and came down over the last second); the base stays at the
    /// icon's size.
    static let startScale = 1.1
    /// Moving at once and at a nearly even pace, braking only towards the end (the owner's
    /// correction of 2026-12-01: a cubic ease-out slowed down all along, and crept for the last
    /// two seconds).
    private static let landing = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 0.39),
                                                  endControlPoint: UnitPoint(x: 0.5, y: 1))
    static func landed(_ t: Double) -> Double { landing.value(at: progress(t, 0, end)) }
    /// The glyph's shadow on the base while it is still high: as on the icon (black at 30%,
    /// blurred by 9.44 and moved 6.61 down and to the right, in the icon's 1024 units), but up to
    /// this many times wider, softer and further, and fainter; it narrows as the glyph comes down
    /// and gives way to the icon's own shadow, which is whole at the landing (the owner's idea).
    static let liftedSpread = 2.0
    /// The base comes in almost at once and slowly, under the strokes being drawn: 0.1 seconds after
    /// the start it begins, blurred by 4 points, and 0.2 seconds before the end it is whole and
    /// sharp (the owner's request of 2026-12-01; seconds as played, so times the speed here).
    static let baseStart = 0.1 * IconIntro.speed, baseEnd = end - 0.2 * IconIntro.speed
    static let baseBlur: CGFloat = 4
    /// On the light window the glyph is outlined in petrol, the dark end of the base's teal, until
    /// the base is under it; and until then it is solid, in the color it has on the finished icon
    /// (read from the icon in the middle of a stroke), so it is drawn in its own color from the
    /// start and turns into the interlaced glyph as the base comes in (the owner's choice of
    /// 2026-12-01).
    private static let petrol = Color(red: 0x0B / 255, green: 0x4F / 255, blue: 0x5C / 255)
    private static let solid = Color(red: 0xD4 / 255, green: 0xEC / 255, blue: 0xEB / 255)
    /// The petrol outline reaches this far past each side of a stroke, in the icon's 1024 units.
    private static let outline: CGFloat = 6
    /// How long the real icon takes to come in over the layers at the end.
    static let handOver = 0.3

    static var icon: some View {
        Image(nsImage: Credits.icon).resizable().interpolation(.high)
    }

    /// 0 before `from`, 1 after `to`, straight in between.
    static func progress(_ t: Double, _ from: Double, _ to: Double) -> Double {
        min(1, max(0, (t - from) / (to - from)))
    }

    private static func easeInOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }

    var body: some View {
        if t >= Self.end {
            Self.icon
        } else {
            // The layers give back the icon only up to the resampling of their edges: the real
            // icon comes in over the last moments, while the glyph is all but still. The two are
            // added, so the half-covered pixels of the rounded edge don't pile up.
            let real = Self.progress(t, Self.end - Self.handOver, Self.end)
            let base = Self.baseShown(t)
            ZStack {
                ZStack {
                    // The base under the glyph, with its blur measured in points on the screen.
                    if base > 0 {
                        Image(nsImage: layers.base).resizable().interpolation(.high)
                            .blur(radius: Self.baseBlur * (1 - base))
                            .opacity(base)
                    }
                    Canvas { context, size in draw(in: &context, size: size) }
                }
                // One layer, then faded: faded one by one, the base showed through the glyph twice
                // over the hand-over and the glyph flashed white.
                .compositingGroup()
                .opacity(1 - real)
                if real > 0 { Self.icon.opacity(real).blendMode(.plusLighter) }
            }
            .compositingGroup()
        }
    }

    /// How much of the base shows, 0 to 1, eased at both ends.
    static func baseShown(_ t: Double) -> Double { easeInOut(progress(t, baseStart, baseEnd)) }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let scale = size.width / 1024
        context.scaleBy(x: scale, y: scale)
        let square = CGRect(x: 0, y: 0, width: 1024, height: 1024)
        let base = Self.baseShown(t)
        // Each stroke drawn so far, nil until it starts.
        let drawn: [Path?] = zip(GlyphStrokes.all, Self.strokes).map { path, span in
            let done = Self.progress(t, span.0, span.1)
            return done > 0 ? path.trimmedPath(from: 0, to: Self.easeInOut(done)) : nil
        }
        let lift = Self.startScale - (Self.startScale - 1) * Self.landed(t)
        // The mask is a hair wider than the strokes, so their soft edges are the glyph's own.
        let mask = StrokeStyle(lineWidth: GlyphStrokes.lineWidth + 2, lineCap: .round, lineJoin: .round)
        context.translateBy(x: 512, y: 512)
        context.scaleBy(x: lift, y: lift)
        context.translateBy(x: -512, y: -512)
        let style = StrokeStyle(lineWidth: GlyphStrokes.lineWidth, lineCap: .round, lineJoin: .round)
        // The faint track of the loading animation, gone once the glyph is whole.
        let track = 1 - Self.progress(t, Self.strokes[2].1, Self.trackEnd)
        if track > 0 {
            for path in GlyphStrokes.all {
                context.stroke(path, with: .color(Theme.accent.opacity(0.16 * track)), style: style)
            }
        }
        // High-quality resampling: the layers are 1024 px and the About panel draws them at 112
        // points, and with the default one the edges of the strokes came out stepped (the owner's
        // 1.6.1 round, Bivio-17).
        let shapes = context.resolve(Image(nsImage: layers.shapes).interpolation(.high).antialiased(true))
        let shadows = layers.shadows.map { context.resolve(Image(nsImage: $0).interpolation(.high).antialiased(true)) }
        if !dark, base < 1 {
            // A petrol line around the strokes, never under them (the glyph lets a little through),
            // gone as the base comes in.
            context.drawLayer { layer in
                layer.opacity = 1 - base
                let ring = StrokeStyle(lineWidth: GlyphStrokes.lineWidth + 2 * Self.outline, lineCap: .round, lineJoin: .round)
                for case let path? in drawn { layer.stroke(path, with: .color(Self.petrol.opacity(0.6)), style: ring) }
                layer.blendMode = .destinationOut
                for case let path? in drawn { layer.stroke(path, with: .color(.white), style: mask) }
            }
        }
        // A stroke's shadow reaches past its edges (offset and blur): it follows the stroke drawn so
        // far through a wider, softened copy of it, and is there whole once the stroke is.
        let reach = StrokeStyle(lineWidth: GlyphStrokes.lineWidth + 80, lineCap: .round, lineJoin: .round)
        context.drawLayer { layer in
            for case let path? in drawn { layer.stroke(path, with: .color(.white), style: mask) }
            layer.blendMode = .sourceIn
            layer.drawLayer { glyph in
                glyph.draw(shapes, in: square)
                for (path, shadow) in zip(drawn, shadows) {
                    guard let path else { continue }
                    glyph.drawLayer { cast in
                        cast.drawLayer { area in
                            area.addFilter(.blur(radius: 12))
                            area.stroke(path, with: .color(.white), style: reach)
                        }
                        cast.blendMode = .sourceIn
                        cast.draw(shadow, in: square)
                    }
                }
                if !dark, base < 1 {
                    glyph.fill(Path(square), with: .color(Self.solid.opacity(1 - base)))
                }
            }
        }
        // Outside the strokes the glyph casts only shadow on the base: it comes in with the base,
        // so at the landing the layers are the real icon.
        // Only around the strokes drawn so far, and never on a stroke still to come: the base comes
        // in while they are drawn, and the shapes in the shadow layers showed through it.
        if base > 0 {
            let whole = t >= Self.strokes[2].1
            let landed = Self.landed(t), high = 1 - landed
            // The lifted shadow reaches further than a stroke's own: a wider area around each.
            let far = StrokeStyle(lineWidth: GlyphStrokes.lineWidth + 160, lineCap: .round, lineJoin: .round)
            context.drawLayer { layer in
                layer.opacity = base
                if !whole {
                    layer.drawLayer { area in
                        area.addFilter(.blur(radius: 16))
                        for case let path? in drawn { area.stroke(path, with: .color(.white), style: far) }
                    }
                    layer.blendMode = .sourceIn
                }
                layer.drawLayer { outside in
                    outside.drawLayer { exact in
                        exact.opacity = landed
                        exact.draw(shapes, in: square)
                        for shadow in shadows { exact.draw(shadow, in: square) }
                    }
                    if high > 0 {
                        let grow = 1 + Self.liftedSpread * high
                        outside.drawLayer { lifted in
                            lifted.opacity = high * (1 - 0.35 * high)
                            lifted.addFilter(.blur(radius: 9.44 * grow))
                            lifted.translateBy(x: 6.61 * grow, y: 6.61 * grow)
                            for case let path? in drawn { lifted.stroke(path, with: .color(.black.opacity(0.3)), style: style) }
                        }
                    }
                    outside.blendMode = .destinationOut
                    for path in GlyphStrokes.all { outside.stroke(path, with: .color(.white), style: mask) }
                }
            }
        }
    }
}
