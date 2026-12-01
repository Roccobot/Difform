import AppKit

/// File › Recent comparisons: up to ten pairs still there, newest first, each opening both
/// items together, then Clear recents (after a confirmation).
@MainActor
final class RecentsMenu: NSObject, NSMenuDelegate {
    static let shared = RecentsMenu()

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let pairs = RecentPairs.shared.available(limit: RecentPairs.inMenu)
        if pairs.isEmpty {
            let none = NSMenuItem(title: L("No recent comparisons"), action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for pair in pairs {
            let item = NSMenuItem(title: "\(pair.leftURL.lastPathComponent)  ⇄  \(pair.rightURL.lastPathComponent)",
                                  action: #selector(openPair(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = [pair.left, pair.right]
            item.image = NSImage(systemSymbolName: pair.isFolder ? "folder" : "doc.on.doc", accessibilityDescription: nil)
            item.toolTip = "\(pair.left)\n\(pair.right)"
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let clear = NSMenuItem(title: L("Clear recents"), action: pairs.isEmpty ? nil : #selector(clearRecents(_:)), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
    }

    @objc private func openPair(_ sender: NSMenuItem) {
        guard let paths = sender.representedObject as? [String], paths.count == 2 else { return }
        let a = URL(fileURLWithPath: paths[0]), b = URL(fileURLWithPath: paths[1])
        // A pair already open is brought forward instead of opened twice.
        if let open = AppController.shared.controllers.first(where: {
            let l = $0.model.left?.url?.standardizedFileURL.path, r = $0.model.right?.url?.standardizedFileURL.path
            return (l == paths[0] && r == paths[1]) || (l == paths[1] && r == paths[0])
        }) {
            open.window?.makeKeyAndOrderFront(nil)
            return
        }
        _ = AppController.shared.openComparison(left: .file(a), right: .file(b))
    }

    @objc private func clearRecents(_ sender: Any?) { Self.confirmClearing() }

    /// Asks once, then clears the list: from this menu and from a recent's context menu on the
    /// start screen (Bivio-08).
    @MainActor static func confirmClearing() {
        let alert = NSAlert()
        alert.messageText = L("Do you really want to clear the recent comparisons?")
        alert.addButton(withTitle: L("Clear"))
        alert.addButton(withTitle: L("Cancel"))
        alert.buttons.first?.hasDestructiveAction = true
        let answer: (NSApplication.ModalResponse) -> Void = { response in
            if response == .alertFirstButtonReturn { RecentPairs.shared.clear() }
        }
        if let window = NSApp.keyWindow { alert.beginSheetModal(for: window, completionHandler: answer) }
        else { answer(alert.runModal()) }
    }
}
