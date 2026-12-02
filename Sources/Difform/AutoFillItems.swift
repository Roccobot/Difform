import AppKit

/// Takes macOS's AutoFill item (contacts, passwords, credit cards) out of Difform's menus: the
/// system adds it to the Edit menu and to the context menu of every text view, and in a diff
/// viewer it has nothing to fill (the owner's 1.7.0 screen test).
/// Author: Rocco Casadei, a.k.a. Roccobot
@MainActor
final class AutoFillItems: NSObject, NSMenuDelegate {
    static let shared = AutoFillItems()
    private var observer: Any?

    /// Watches every menu that opens, context menus included, and strips it.
    static func install() {
        guard shared.observer == nil else { return }
        shared.observer = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification,
                                                                 object: nil, queue: nil) { note in
            guard let menu = note.object as? NSMenu else { return }
            MainActor.assumeIsolated { strip(menu) }
        }
        // The system adds the item to the Edit menu once the main menu is set: out it goes, then
        // and every time the menu is validated or opened (the delegate, below).
        DispatchQueue.main.async { stripMainMenu() }
    }

    static func stripMainMenu() {
        for item in NSApp.mainMenu?.items ?? [] { if let m = item.submenu { strip(m) } }
    }

    /// The item is known by its identifier, or by its submenu's commands, never by its title,
    /// which the system translates.
    static func isAutoFill(_ item: NSMenuItem) -> Bool {
        if item.identifier?.rawValue.localizedCaseInsensitiveContains("AutoFill") == true { return true }
        return item.submenu?.items.contains { $0.action.map(NSStringFromSelector)?.hasPrefix("_handleInsertFrom") == true } == true
    }

    /// Removes the item, and a separator it leaves doubled or at an end.
    static func strip(_ menu: NSMenu) {
        let found = menu.items.filter(isAutoFill)
        guard !found.isEmpty else { return }
        found.forEach(menu.removeItem)
        var previousWasSeparator = true
        for item in menu.items {
            if item.isSeparatorItem && previousWasSeparator { menu.removeItem(item); continue }
            previousWasSeparator = item.isSeparatorItem
        }
        if let last = menu.items.last, last.isSeparatorItem { menu.removeItem(last) }
    }

    // The Edit menu: before every validation and opening, the system's item may be back.
    func menuNeedsUpdate(_ menu: NSMenu) { Self.strip(menu) }
    func menuWillOpen(_ menu: NSMenu) { Self.strip(menu) }
}
