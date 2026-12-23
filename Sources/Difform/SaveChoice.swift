import AppKit
import SwiftUI

/// The sheet shown before saving a comparison: the two ways to save it side by side, in one
/// card split in two like the start screen's, each with what it does and its own button.
@MainActor
enum SaveChoice {
    /// Shows the sheet on `window`; `choose` gets true for a package, false for references.
    /// With `closeAnyway`, the sheet asks about closing a comparison with unsaved notes
    /// (Bivio-20): `title` and `subtitle` say so, and a red Don't save button closes without
    /// saving. With `saveFiles` too, the edits are pending as well, and one sheet asks about both
    /// (the owner's 1.7.0 round, 15): a yellow button saves the files alone.
    static func present(on window: NSWindow, title: String = L("Save the comparison"),
                        subtitle: String = L("Two ways to keep it. Either one opens again with a double click."),
                        closeAnyway: (() -> Void)? = nil, saveFiles: (() -> Void)? = nil, cancelled: @escaping () -> Void = {},
                        choose: @escaping (Bool) -> Void) {
        let sheet = NSWindow(contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        sheet.titlebarAppearsTransparent = true
        sheet.titleVisibility = .hidden
        func ending(_ action: (() -> Void)?) -> (() -> Void)? {
            action.map { act in
                { [weak window, weak sheet] in
                    guard let window, let sheet else { return }
                    window.endSheet(sheet)
                    act()
                }
            }
        }
        let host = NSHostingController(rootView: SaveChoiceView(title: title, subtitle: subtitle, closeAnyway: ending(closeAnyway),
                                                                saveFiles: ending(saveFiles)) { [weak window, weak sheet] picked in
            guard let window, let sheet else { return }
            window.endSheet(sheet)
            // The save panel opens once this sheet has gone.
            if let picked { DispatchQueue.main.async { choose(picked) } } else { cancelled() }
        })
        sheet.contentViewController = host
        sheet.setContentSize(host.view.fittingSize)
        window.beginSheet(sheet)
    }
}

struct SaveChoiceView: View {
    var title = L("Save the comparison")
    var subtitle = L("Two ways to keep it. Either one opens again with a double click.")
    var closeAnyway: (() -> Void)? = nil
    var saveFiles: (() -> Void)? = nil
    let close: (Bool?) -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var exportKey: String { ShortcutStore.shared.shortcut(for: .exportPackage)?.display ?? "⌘E" }

    private func cancelButton(large: Bool = false) -> some View {
        Button(L("Cancel")) { close(nil) }
            .buttonStyle(AppButtonStyle(large: large, wide: large))
            .keyboardShortcut(.cancelAction)
    }

    /// Don't save, in a lighter red than the system's (the owner's 1.6.2 round, 03).
    private static let closeRed = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.85, green: 0.36, blue: 0.33, alpha: 1)
            : NSColor(srgbRed: 0.95, green: 0.46, blue: 0.43, alpha: 1)
    })

    /// Save the files only, in yellow (the owner's 1.7.0 round, 15).
    private static let filesYellow = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.86, green: 0.69, blue: 0.29, alpha: 1)
            : NSColor(srgbRed: 0.96, green: 0.80, blue: 0.42, alpha: 1)
    })

    private var packageHalf: some View {
        SaveChoiceHalf(symbol: "shippingbox", title: L("Package with copies"), fileExtension: ".difform",
                       summary: L("A copy of A and B as they are now, in one file."),
                       points: [L("The whole history of edits is applied to the copies in the package, together with the notes."),
                                L("The original files are never changed."),
                                LF("You can export the copies whenever you like (%@).", exportKey)],
                       button: L("Save package…"), recommended: closeAnyway != nil) { close(true) }
    }

    var body: some View {
        let card = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                Text(subtitle)
                    .font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Closing with unsaved notes: Don't save, Cancel and, with pending edits, Save the files
            // only, in a row above the card, so they stand apart from the card's button; notes are
            // kept only in a package, so the card offers that alone (the owner's 1.6.2 round, 03,
            // his choice Dre-01 and his 1.7.0 round, 15).
            if let closeAnyway {
                HStack(spacing: 12) {
                    Button(L("Don't save"), role: .destructive, action: closeAnyway)
                        .buttonStyle(ProminentButtonStyle(tint: Self.closeRed, large: true, wide: true))
                    cancelButton(large: true)
                    if let saveFiles {
                        Button(L("Save the files only"), action: saveFiles)
                            .buttonStyle(ProminentButtonStyle(tint: Self.filesYellow, large: true, wide: true))
                    }
                }
            }
            ZStack {
                HStack(spacing: 0) {
                    if closeAnyway == nil {
                    SaveChoiceHalf(symbol: "link", title: L("References to the files"), fileExtension: ".dre",
                                   summary: L("A small file that stores\nthe paths of A and B, without the notes."),
                                   points: [L("Edits are applied to the original files."),
                                            L("It finds the files even after you move or rename them."),
                                            L("A deleted file is replaced (when you ask) by another.")],
                                   button: L("Save as…")) { close(false) }
                    Theme.divider.frame(width: 1).padding(.vertical, 24)
                    }
                    packageHalf
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(Theme.surface)
                .clipShape(card)
                .overlay(card.strokeBorder(Theme.divider, lineWidth: 1))
                .shadow(color: .black.opacity(colorScheme == .light ? 0.05 : 0), radius: 8, y: 2)
            }
            // Saving alone: Cancel on the right, under the card. Closing: what the package keeps.
            if closeAnyway == nil {
                HStack {
                    Spacer()
                    cancelButton()
                }
            } else {
                Text(L("The package keeps the notes and the history of the comparison."))
                    .font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 26)
        .padding(.bottom, 20)
        .frame(width: closeAnyway == nil ? 680 : (saveFiles == nil ? 460 : 560))
        .background(Theme.background)
    }
}

private struct SaveChoiceHalf: View {
    let symbol: String
    let title: String
    let fileExtension: String
    let summary: String
    let points: [String]
    let button: String
    /// Alone in the card that closes with notes: marked as the recommended way, a line under the
    /// summary, and the button large and as wide as the card, so it is the one the eye goes to
    /// (the owner's 1.7.0 screen test and round, 15, and his 1.10.0 notes, B).
    var recommended = false
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.accent.opacity(0.14))
                    Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.accent)
                }
                .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                    Text(fileExtension).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.secondaryText)
                }
                if recommended {
                    Spacer(minLength: 8)
                    Text(L("Recommended"))
                        .textCase(.uppercase)
                        .font(.system(size: 10, weight: .bold)).kerning(0.6)
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(Theme.accent.opacity(0.12)))
                }
            }
            Text(summary)
                .font(.system(size: 13))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if recommended { Theme.divider.frame(height: 1) }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(points, id: \.self) { point in
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.accent)
                        Text(point).font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 4)
            Button(button, action: action)
                .buttonStyle(ProminentButtonStyle(tint: Theme.accent, large: recommended, wide: recommended))
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
