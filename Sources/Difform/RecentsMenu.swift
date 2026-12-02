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
        for (index, pair) in pairs.enumerated() {
            let item = NSMenuItem(title: pair.title ?? "\(pair.leftURL.lastPathComponent)  \(RecentPairs.arrow)  \(pair.rightURL.lastPathComponent)",
                                  action: #selector(openPair(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.image = NSImage(systemSymbolName: pair.package != nil ? "shippingbox" : pair.isFolder ? "folder" : "doc.on.doc", accessibilityDescription: nil)
            item.toolTip = pair.package ?? "\(pair.left)\n\(pair.right)"
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let clear = NSMenuItem(title: L("Clear recents"), action: pairs.isEmpty ? nil : #selector(clearRecents(_:)), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
    }

    @objc private func openPair(_ sender: NSMenuItem) {
        let pairs = RecentPairs.shared.available(limit: RecentPairs.inMenu)
        guard pairs.indices.contains(sender.tag) else { return }
        RecentPairs.open(pairs[sender.tag])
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
