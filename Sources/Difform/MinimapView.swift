import AppKit
import DifformCore
import SwiftUI

/// Where each change sits along the whole text, as fractions of the total height.
struct MinimapMarker: Equatable {
    var start: CGFloat
    var end: CGFloat
    var kind: ChangeKind
    var changeIndex: Int
}

struct MinimapLayout: Equatable {
    var markers: [MinimapMarker] = []
    var noteFractions: [CGFloat] = []
    /// Estimated top of each display item, and the estimated height of the whole list.
    var offsets: [CGFloat] = []
    var heights: [CGFloat] = []
    var total: CGFloat = 1

    static func == (a: MinimapLayout, b: MinimapLayout) -> Bool {
        a.markers == b.markers && a.noteFractions == b.noteFractions && a.total == b.total
    }

    /// Estimates each item's height the way the list will draw it (wrapped lines included),
    /// so markers line up with the scrolled text.
    @MainActor
    static func build(items: [DisplayItem], comparison: TextComparison, notes: [AgentNote], metrics: TextMetrics, width: CGFloat, prefs: Prefs) -> MinimapLayout {
        let unified = prefs.viewMode == .unified
        let gutter = metrics.digitsWidth * (unified ? 2 : 1) + max(14, metrics.charWidth * 1.6) + 8
        let columnWidth = max(40, (unified ? width : (width - CenterGutter.width) / 2) - gutter)
        let charsPerLine = max(1, Int(columnWidth / max(1, metrics.charWidth)))
        let wrap = prefs.wrapLines
        let lineH = metrics.lineHeight

        func height(of lines: ArraySlice<String>) -> CGFloat {
            if !wrap { return CGFloat(lines.count) * lineH }
            var total: CGFloat = 0
            for line in lines {
                let count = line.utf16.count
                total += CGFloat(max(1, (count + charsPerLine - 1) / charsPerLine)) * lineH
            }
            return total
        }

        var heights: [CGFloat] = []
        heights.reserveCapacity(items.count)
        var kinds: [(ChangeKind, Int)?] = []
        var noteIdx: [Int] = []
        for (k, item) in items.enumerated() {
            switch item.kind {
            case .row(let r):
                let row = comparison.rows[r]
                let hl = height(of: comparison.left.lines[row.left])
                let hr = height(of: comparison.right.lines[row.right])
                let h: CGFloat
                if row.kind == .equal { h = max(hl, hr, lineH) }
                else if unified { h = max(lineH, hl + hr) }
                else { h = max(hl, hr, 4) }
                heights.append(h)
                kinds.append(row.kind == .equal ? nil : (row.kind, row.changeIndex ?? 0))
            case .collapsed:
                heights.append(metrics.lineHeight + 4)
                kinds.append(nil)
            case .note:
                heights.append(56)
                kinds.append(nil)
                noteIdx.append(k)
            }
        }
        let total = max(1, heights.reduce(0, +))
        var layout = MinimapLayout()
        layout.total = total
        layout.heights = heights
        layout.offsets.reserveCapacity(heights.count)
        var y: CGFloat = 0
        for (k, h) in heights.enumerated() {
            layout.offsets.append(y)
            if let (kind, ci) = kinds[k] {
                layout.markers.append(MinimapMarker(start: y / total, end: (y + h) / total, kind: kind, changeIndex: ci))
            }
            if noteIdx.contains(k) { layout.noteFractions.append(y / total) }
            y += h
        }
        return layout
    }
}

struct MinimapView: View {
    @ObservedObject var model: ComparisonModel
    let viewport: ViewportState
    @ObservedObject var prefs = Prefs.shared
    let comparison: TextComparison
    let metrics: TextMetrics
    let scrollTo: (CGFloat) -> Void

    var body: some View {
        GeometryReader { geo in
            let layout = model.minimapLayout(comparison: comparison, metrics: metrics, prefs: prefs)
            ZStack(alignment: .topLeading) {
                MinimapScaledMarkers(viewport: viewport, layout: layout, current: model.currentChange, focus: model.agentFocus)
                MinimapViewportView(viewport: viewport)
                MinimapNoteDots(viewport: viewport, fractions: layout.noteFractions, onLeft: prefs.minimapPosition == .left)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let total = max(viewport.content, viewport.visible, 1)
                        let fraction = min(1, max(0, value.location.y / max(1, geo.size.height)))
                        let target = fraction * total - viewport.visible / 2
                        scrollTo(max(0, min(target, viewport.content - viewport.visible)))
                    }
            )
        }
        .background(Theme.barBackground)
        .tip(L("Minimap: click or drag to move through the text"))
    }
}

/// Text shorter than the window fills only its share of the minimap.
struct MinimapScaledMarkers: View {
    @ObservedObject var viewport: ViewportState
    @Environment(\.colorScheme) private var colorScheme
    let layout: MinimapLayout
    let current: Int?
    let focus: Int?

    var body: some View {
        let scale = min(1, max(0.05, viewport.content / max(1, viewport.visible)))
        MinimapMarkersView(layout: layout, scale: (scale * 100).rounded() / 100, current: current, focus: focus, scheme: colorScheme, palette: Theme.paletteKey)
            .equatable()
    }
}

struct MinimapMarkersView: View, Equatable {
    let layout: MinimapLayout
    var scale: CGFloat = 1
    let current: Int?
    let focus: Int?
    /// Part of the equality, so switching between light and dark redraws the markers.
    let scheme: ColorScheme
    let palette: String

    var body: some View {
        Canvas { ctx, full in
            let size = CGSize(width: full.width, height: full.height * scale)
            let inset: CGFloat = 6
            let column = (size.width - inset * 2 - 4) / 2
            let leftX = inset, rightX = leftX + column + 4
            // Faint guides for the two sides.
            ctx.fill(Path(CGRect(x: leftX, y: 0, width: column, height: full.height)), with: .color(Theme.divider.opacity(0.6)))
            ctx.fill(Path(CGRect(x: rightX, y: 0, width: column, height: full.height)), with: .color(Theme.divider.opacity(0.6)))
            for m in layout.markers {
                let y = m.start * size.height
                let h = max(2, (m.end - m.start) * size.height)
                let color = Theme.accent(m.kind)
                let selected = m.changeIndex == current
                switch m.kind {
                case .change:
                    ctx.fill(Path(CGRect(x: leftX, y: y, width: column, height: h)), with: .color(color.opacity(selected ? 1 : 0.75)))
                    ctx.fill(Path(CGRect(x: rightX, y: y, width: column, height: h)), with: .color(color.opacity(selected ? 1 : 0.75)))
                case .deletion:
                    ctx.fill(Path(CGRect(x: leftX, y: y, width: column, height: h)), with: .color(color.opacity(selected ? 1 : 0.8)))
                    ctx.fill(Path(CGRect(x: rightX, y: y, width: column, height: 1.5)), with: .color(color.opacity(0.8)))
                case .insertion:
                    ctx.fill(Path(CGRect(x: rightX, y: y, width: column, height: h)), with: .color(color.opacity(selected ? 1 : 0.8)))
                    ctx.fill(Path(CGRect(x: leftX, y: y, width: column, height: 1.5)), with: .color(color.opacity(0.8)))
                case .equal:
                    break
                }
                if selected {
                    ctx.stroke(Path(roundedRect: CGRect(x: 1.5, y: y - 1.5, width: size.width - 3, height: h + 3), cornerRadius: 2), with: .color(.primary.opacity(0.7)), lineWidth: 1.5)
                }
                if m.changeIndex == focus {
                    ctx.fill(Path(ellipseIn: CGRect(x: size.width - 6, y: y, width: 5, height: 5)), with: .color(Theme.accent))
                }
            }
        }
    }
}

/// Each note's dot sits on the line between the text and the minimap, half over each, so it
/// never reads as part of a change (the owner's mockup in the 1.7.0 screen test; before, the dots
/// had a lane of their own inside the minimap). It draws past the minimap's edge on purpose.
struct MinimapNoteDots: View {
    @ObservedObject var viewport: ViewportState
    let fractions: [CGFloat]
    /// The minimap is on the left of the text, so the dots go on its right edge.
    let onLeft: Bool

    var body: some View {
        GeometryReader { geo in
            let scale = min(1, max(0.05, viewport.content / max(1, viewport.visible)))
            // The divider is 1 pt wide, outside the minimap: the dot is centered on it.
            let x = onLeft ? geo.size.width + 0.5 : -0.5
            ForEach(Array(fractions.enumerated()), id: \.offset) { _, f in
                Circle()
                    .fill(Theme.noteEdge)
                    .frame(width: 6, height: 6)
                    .overlay(Circle().stroke(Theme.text.opacity(0.45), lineWidth: 1).frame(width: 8, height: 8))
                    .position(x: x, y: f * geo.size.height * (scale * 100).rounded() / 100 + 3)
            }
        }
        .allowsHitTesting(false)
    }
}

struct MinimapViewportView: View {
    @ObservedObject var viewport: ViewportState

    var body: some View {
        GeometryReader { geo in
            let total = max(1, viewport.content, viewport.visible)
            let y = viewport.offset / total * geo.size.height
            let h = max(12, min(1, min(viewport.visible, viewport.content) / total) * geo.size.height)
            // The visible part, like a scroller's knob: a neutral veil with a strong neutral edge
            // (the text color), clear on every palette and in both themes.
            RoundedRectangle(cornerRadius: 3)
                .fill(Theme.text.opacity(0.10))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.text.opacity(0.6), lineWidth: 2))
                .frame(width: geo.size.width - 2, height: h)
                .offset(x: 1, y: min(max(0, y), geo.size.height - h))
                .allowsHitTesting(false)
        }
    }
}
