import SwiftUI

/// Short confirmations shown inside the windows (theme or language changed). They are part of
/// each window, not separate panels, and fade out on their own.
@MainActor
final class ToastCenter: ObservableObject {
    static let shared = ToastCenter()

    struct Toast: Equatable {
        let id: UUID
        let symbol: String
        let text: String
        /// The title of the toast's button (Undo), if it has one.
        var actionTitle: String? = nil
    }

    @Published private(set) var current: Toast?
    private var hideTask: Task<Void, Never>?
    /// The current toast's button, and what happens when it goes (on its own, or replaced).
    private var action: (() -> Void)?
    private var onEnd: (() -> Void)?

    nonisolated static let visibleSeconds = 1.8

    /// `seconds`: how long it stays, longer for a notice the person must not miss. A toast with
    /// `actionTitle` has a button (Undo, the owner's 1.13.0 request); `onEnd` runs once it is gone,
    /// whether it timed out or a new toast took its place.
    func show(_ text: String, symbol: String, seconds: Double = visibleSeconds, actionTitle: String? = nil,
              action: (() -> Void)? = nil, onEnd: (() -> Void)? = nil) {
        let previousEnd = self.onEnd
        self.onEnd = nil
        self.action = nil
        previousEnd?()
        // The screenshot mode's scenes show the app at rest: no notice over the text, unless the
        // scene is the notice itself (DIFFORM_DEMO_TOAST).
        if AppController.shared.screenshotMode, ProcessInfo.processInfo.environment["DIFFORM_DEMO_TOAST"] == nil {
            if let onEnd { Task { try? await Task.sleep(for: .seconds(seconds)); onEnd() } }
            return
        }
        let toast = Toast(id: UUID(), symbol: symbol, text: text, actionTitle: action == nil ? nil : actionTitle)
        self.action = action
        self.onEnd = onEnd
        withAnimation(.easeOut(duration: 0.18)) { current = toast }
        // Gone in two seconds, and away from the focus: VoiceOver is told what it says.
        AccessibilityNotification.Announcement(text).post()
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, self.current?.id == toast.id else { return }
            self.end()
        }
    }

    /// The toast's button: its action, and the toast goes.
    func performAction() {
        let action = self.action
        self.action = nil
        self.onEnd = nil
        withAnimation(.easeIn(duration: 0.2)) { current = nil }
        hideTask?.cancel()
        action?()
    }

    private func end() {
        let onEnd = self.onEnd
        self.onEnd = nil
        self.action = nil
        withAnimation(.easeIn(duration: 0.25)) { current = nil }
        onEnd?()
    }
}

struct ToastOverlay: View {
    @ObservedObject var center = ToastCenter.shared

    var body: some View {
        VStack {
            Spacer()
            if let toast = center.current {
                HStack(spacing: 8) {
                    Image(systemName: toast.symbol).foregroundStyle(Theme.accentText)
                    Text(toast.text).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text)
                    if let title = toast.actionTitle {
                        Button(title) { center.performAction() }
                            .buttonStyle(.plain)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.accentText)
                            .padding(.leading, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                // A floating message on Liquid Glass: the regular glass frosts the text beneath
                // enough to keep the message readable; a soft shadow sets it apart.
                .glassEffect(.regular, in: Capsule())
                .shadow(color: .black.opacity(0.22), radius: 14, y: 4)
                .padding(.horizontal, 2)
                .padding(.bottom, 52)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(toast.id)
                .accessibilityAddTraits(.updatesFrequently)
                // Only a toast with a button takes clicks; the rest of the window stays usable.
                .allowsHitTesting(toast.actionTitle != nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
