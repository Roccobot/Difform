import AppKit
import Combine
import SwiftUI

/// A tooltip that always shows: SwiftUI's `.help` is not reliable on plain buttons inside a
/// hosting view, so an AppKit view that lets clicks through carries the text.
struct TooltipModifier: ViewModifier {
    let text: String

    func body(content: Content) -> some View {
        content
            .help(text)
            .overlay(TooltipArea(text: text).allowsHitTesting(false))
            .accessibilityHint(text)
    }
}

/// A tooltip only when there is a text: nil adds no view at all.
struct OptionalTip: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if let text, !text.isEmpty { content.modifier(TooltipModifier(text: text)) } else { content }
    }
}

private struct TooltipArea: NSViewRepresentable {
    let text: String

    final class PassThroughView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> NSView {
        let view = PassThroughView()
        view.toolTip = text.isEmpty ? nil : text
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        view.toolTip = text.isEmpty ? nil : text
    }
}

extension View {
    /// Tooltip for a control without a visible label.
    func tip(_ text: String) -> some View { modifier(TooltipModifier(text: text)) }

    /// Tooltip with the command's name and its current shortcut, e.g. "Next difference (⌘↓)".
    /// It is also the control's name for VoiceOver, which would read the symbol's own.
    @MainActor func tip(_ command: CommandID) -> some View {
        modifier(TooltipModifier(text: command.tooltip)).accessibilityLabel(command.title)
    }
}

extension CommandID {
    @MainActor var tooltip: String {
        if let s = ShortcutStore.shared.shortcut(for: self) { return "\(title) (\(s.display))" }
        return title
    }
}

/// The toolbar's segmented controls, native so every segment has its own tooltip.
@MainActor
final class PrefsSegmentedControl: NSSegmentedControl {
    private var cancellable: AnyCancellable?
    private let values: [String]
    private let onSelect: (String) -> Void

    init(symbols: [String], values: [String], tooltips: [String], current: AnyPublisher<String, Never>, onSelect: @escaping (String) -> Void) {
        self.values = values
        self.onSelect = onSelect
        super.init(frame: .zero)
        segmentCount = symbols.count
        trackingMode = .selectOne
        segmentStyle = .separated
        for (i, symbol) in symbols.enumerated() {
            setImage(NSImage(systemSymbolName: symbol, accessibilityDescription: tooltips[i]), forSegment: i)
            setToolTip(tooltips[i], forSegment: i)
            setWidth(32, forSegment: i)
        }
        target = self
        action = #selector(changed)
        cancellable = current.sink { [weak self] value in
            guard let self, let i = self.values.firstIndex(of: value) else { return }
            self.selectedSegment = i
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func changed() {
        guard selectedSegment >= 0, selectedSegment < values.count else { return }
        onSelect(values[selectedSegment])
    }
}
