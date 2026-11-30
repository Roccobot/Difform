import SwiftUI

/// The short tour of the first launch: five steps, each lighting one part of the window and
/// dimming the rest, with what to know about it and its main shortcuts.
enum TourArea: Hashable { case paths, text, toolbar, toggles, lineByLine, whole }

struct TourStepInfo {
    let area: TourArea
    let title: String
    let text: String
}

enum Tour {
    @MainActor static var steps: [TourStepInfo] {
        // Shortcuts between backticks: the card draws each in its own box (KeyCaps).
        func key(_ c: CommandID) -> String { "`" + (ShortcutStore.shared.shortcut(for: c)?.display ?? "?") + "`" }
        return [
            // {symbol} draws that SF Symbol in the text, as the toolbar shows it; \n starts a new
            // line where a sentence would otherwise begin at the end of one (the owner's breaks).
            TourStepInfo(area: .paths, title: L("Left and right = A and B"),
                         text: L("Compare two text files by opening them from Difform or by dragging them, together or one at a time, onto the app's window or the Dock icon. One shows on the left (A), the other on the right (B).")),
            TourStepInfo(area: .text, title: L("From one difference to the next"),
                         text: LF("Use the arrows at the bottom right or %@ and %@ to move from one result to the next. The minimap at the side shows them all at a glance and works as a visual scroll bar.",
                                  key(.previousChange), key(.nextChange))),
            TourStepInfo(area: .toolbar, title: L("Read, correct, edit"),
                         text: LF("At first the files are read-only {lock.fill}. Click the open\nlock {lock.open.fill} or press %@ to switch to semi-manual mode. Click {square.and.pencil} or press %@ to enter free\u{00A0}editing. %@\u{00A0}confirms the changes.\nWith the buttons beside a difference, or %@ %@, you copy A's version into B or the other way round.",
                                  key(.editSelected), key(.editWholeFiles), key(.editWholeFiles), key(.copyToRight), key(.copyToLeft))),
            TourStepInfo(area: .toggles, title: L("Switches"),
                         text: L("If you want several consecutive different lines to count each as a change of its own instead of one block, turn on the line-by-line comparison. You can also choose how to treat trailing spaces, whether to show line numbers, whether to collapse long runs of equal lines in the view, and whether long lines wrap.")),
            TourStepInfo(area: .whole, title: L("All set!"),
                         text: L("One last tip: customize the keyboard shortcuts, or add a second key combination, in Settings. To see this welcome tour again, you'll find it in the Help menu.")),
        ]
    }
}

/// Marks a view as the part of the window a tour step lights.
struct TourAnchorKey: PreferenceKey {
    static let defaultValue: [TourArea: Anchor<CGRect>] = [:]
    static func reduce(value: inout [TourArea: Anchor<CGRect>], nextValue: () -> [TourArea: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    func tourArea(_ area: TourArea) -> some View {
        // Added to what the views inside report (anchorPreference would replace it).
        transformAnchorPreference(key: TourAnchorKey.self, value: .bounds) { $0[area] = $1 }
    }
}

/// The dimmed window with the lit part, and the card that explains it.
struct TourOverlay: View {
    @ObservedObject var model: ComparisonModel
    let anchors: [TourArea: Anchor<CGRect>]
    /// The card's height as drawn: it grows with its text (in Italian a step can take seven
    /// lines), and the card goes above or below the lit part by how tall it really is.
    @State private var cardHeight: CGFloat = 190

    var body: some View {
        if let index = model.tourStep {
            let steps = Tour.steps
            let step = steps[min(index, steps.count - 1)]
            GeometryReader { geo in
                let size = geo.size
                let lit = litRect(step.area, geo: geo)
                ZStack(alignment: .topLeading) {
                    // The dimmed window with a hole where the step's part is.
                    Path { p in
                        p.addRect(CGRect(origin: .zero, size: size))
                        if let lit { p.addRoundedRect(in: lit, cornerSize: CGSize(width: 10, height: 10)) }
                    }
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    if let lit {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent, lineWidth: 2)
                            .frame(width: lit.width, height: lit.height)
                            .offset(x: lit.minX, y: lit.minY)
                            .allowsHitTesting(false)
                    }
                    // The line-by-line switch, the one that matters most, gets a ring of its own.
                    if step.area == .toggles, let anchor = anchors[.lineByLine] {
                        let r = geo[anchor].insetBy(dx: -3, dy: -3)
                        RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.accent, lineWidth: 2.5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accent.opacity(0.18)))
                            .frame(width: r.width, height: r.height)
                            .offset(x: r.minX, y: r.minY)
                            .allowsHitTesting(false)
                    }
                    card(step, index: index, count: steps.count)
                        .frame(width: 380)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
                        .offset(cardOffset(lit: lit, size: size))
                }
            }
            .ignoresSafeArea()
            .transition(.opacity)
            .onExitCommand { model.tourStep = nil }
        }
    }

    private func litRect(_ area: TourArea, geo: GeometryProxy) -> CGRect? {
        switch area {
        case .whole: return nil
        case .toolbar:
            // The toolbar is AppKit's, outside SwiftUI: its controls sit at the top right.
            return CGRect(x: max(0, geo.size.width - 440), y: 6, width: 434, height: 40)
        default:
            guard let anchor = anchors[area] else { return nil }
            return geo[anchor].insetBy(dx: -4, dy: -4)
        }
    }

    private func cardOffset(lit: CGRect?, size: CGSize) -> CGSize {
        let width: CGFloat = 380, height = cardHeight
        guard let lit else { return CGSize(width: (size.width - width) / 2, height: (size.height - height) / 2) }
        let x = min(max(16, lit.midX - width / 2), size.width - width - 16)
        // Below the lit part when there is room, otherwise above it, otherwise inside it.
        if lit.maxY + 16 + height < size.height { return CGSize(width: x, height: lit.maxY + 16) }
        if lit.minY - 16 - height > 0 { return CGSize(width: x, height: lit.minY - 16 - height) }
        return CGSize(width: x, height: lit.midY - height / 2)
    }

    private func card(_ step: TourStepInfo, index: Int, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(step.title).font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("\(index + 1)/\(count)").font(.system(size: 11).monospacedDigit()).foregroundStyle(Theme.secondaryText)
            }
            KeyCaps.text(step.text, fontSize: 13)
                // Every line as tall as one holding a shortcut's box, so the lines are evenly spaced.
                .lineHeight(.exact(points: 22))
                .font(.system(size: 13))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                // On the last step there is nothing left to skip.
                if index + 1 < count {
                    Button(L("Close")) { model.tourStep = nil }
                        .buttonStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
                Spacer()
                if index > 0 {
                    Button(L("Back")) { model.tourStep = index - 1 }.buttonStyle(AppButtonStyle(compact: true))
                }
                Button(index + 1 < count ? L("Next") : L("Done")) {
                    model.tourStep = index + 1 < count ? index + 1 : nil
                }
                .buttonStyle(ProminentButtonStyle(tint: Theme.accent, compact: true))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.divider))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 6)
    }
}
