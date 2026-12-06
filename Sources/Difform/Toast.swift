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
    }

    @Published private(set) var current: Toast?
    private var hideTask: Task<Void, Never>?

    nonisolated static let visibleSeconds = 1.8

    /// `seconds`: how long it stays, longer for a notice the person must not miss.
    func show(_ text: String, symbol: String, seconds: Double = visibleSeconds) {
        // The screenshot mode's scenes show the app at rest: no notice over the text, unless the
        // scene is the notice itself (DIFFORM_DEMO_TOAST).
        if AppController.shared.screenshotMode, ProcessInfo.processInfo.environment["DIFFORM_DEMO_TOAST"] == nil { return }
        let toast = Toast(id: UUID(), symbol: symbol, text: text)
        withAnimation(.easeOut(duration: 0.18)) { current = toast }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, self.current?.id == toast.id else { return }
            withAnimation(.easeIn(duration: 0.25)) { self.current = nil }
        }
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
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}
