import AppKit

/// The menu bar, built in code so every shortcut can be changed in Settings.
@MainActor
enum MainMenu {
    private static var commandItems: [CommandID: NSMenuItem] = [:]
    /// Hidden items that carry each command's alternate shortcut.
    private static var alternateItems: [CommandID: NSMenuItem] = [:]

    static func install() {
        let main = NSMenu()
        main.addItem(submenu(appMenu()))
        main.addItem(submenu(fileMenu()))
        main.addItem(submenu(editMenu()))
        main.addItem(submenu(viewMenu()))
        main.addItem(submenu(navigateMenu()))
        main.addItem(submenu(mergeMenu()))
        let window = windowMenu()
        main.addItem(submenu(window))
        let help = NSMenu(title: L("Help"))
        help.addItem(withTitle: L("Show the tour"), action: #selector(AppController.showTour(_:)), keyEquivalent: "")
        if !Edition.isAppStore {
            help.addItem(withTitle: L("Command line and Git"), action: #selector(AppController.installCommandLineTool(_:)), keyEquivalent: "")
        }
        main.addItem(submenu(help))
        NSApp.mainMenu = main
        NSApp.windowsMenu = window
        NSApp.helpMenu = help
        refreshShortcuts()
    }

    /// The menu item of a command's shortcut slot, for validation by KeyRouter.
    static func item(for command: CommandID, slot: Int) -> NSMenuItem? {
        slot == 0 ? commandItems[command] : alternateItems[command]
    }

    static func refreshShortcuts() {
        let store = ShortcutStore.shared
        func assign(_ item: NSMenuItem, _ s: Shortcut?) {
            // The menu shows the key as set (⌘\, not ⌘ù); KeyRouter finds the physical key.
            item.allowsAutomaticKeyEquivalentLocalization = false
            item.allowsAutomaticKeyEquivalentMirroring = false
            if let s {
                item.keyEquivalent = s.key
                item.keyEquivalentModifierMask = s.flags
            } else {
                item.keyEquivalent = ""
                item.keyEquivalentModifierMask = []
            }
        }
        for (command, item) in commandItems { assign(item, store.shortcut(for: command)) }
        for (command, item) in alternateItems { assign(item, store.shortcut(for: command, slot: 1)) }
    }

    private static func submenu(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    private static func add(_ command: CommandID, to menu: NSMenu) {
        let item = NSMenuItem(title: command.title, action: command.selector, keyEquivalent: "")
        menu.addItem(item)
        commandItems[command] = item
        let alternate = NSMenuItem(title: command.title, action: command.selector, keyEquivalent: "")
        alternate.isHidden = true
        alternate.allowsKeyEquivalentWhenHidden = true
        menu.addItem(alternate)
        alternateItems[command] = alternate
    }

    private static func appMenu() -> NSMenu {
        let m = NSMenu(title: "Difform")
        m.addItem(withTitle: L("About Difform"), action: #selector(AppController.showAbout(_:)), keyEquivalent: "")
        #if !APPSTORE
        // Sparkle's usual place, with no shortcut, as in other Mac apps; the Store updates its edition.
        m.addItem(withTitle: L("Check for updates…"), action: #selector(AppController.checkForUpdates(_:)), keyEquivalent: "")
        #endif
        m.addItem(.separator())
        m.addItem(withTitle: L("Settings…"), action: #selector(AppController.showSettings(_:)), keyEquivalent: ",")
        // The App Store edition runs in the sandbox, which can't install a command or set up Git.
        if !Edition.isAppStore {
            m.addItem(withTitle: L("Install command line tool…"), action: #selector(AppController.installCommandLineTool(_:)), keyEquivalent: "")
            m.addItem(withTitle: L("Set up Git…"), action: #selector(AppController.configureGit(_:)), keyEquivalent: "")
        }
        m.addItem(.separator())
        let services = NSMenuItem(title: L("Services"), action: nil, keyEquivalent: "")
        let servicesMenu = NSMenu(title: L("Services"))
        services.submenu = servicesMenu
        NSApp.servicesMenu = servicesMenu
        m.addItem(services)
        m.addItem(.separator())
        m.addItem(withTitle: L("Hide Difform"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let others = m.addItem(withTitle: L("Hide others"), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        m.addItem(withTitle: L("Show all"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: L("Quit Difform"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return m
    }

    private static func fileMenu() -> NSMenu {
        let m = NSMenu(title: L("File"))
        add(.newComparison, to: m)
        add(.openFiles, to: m)
        // Filled each time it opens (RecentsMenu), so it always shows the pairs still there.
        let recent = NSMenuItem(title: L("Recent comparisons"), action: nil, keyEquivalent: "")
        let recentMenu = NSMenu(title: L("Recent comparisons"))
        recentMenu.delegate = RecentsMenu.shared
        recent.submenu = recentMenu
        m.addItem(recent)
        // Pasted texts a crash left behind: shown only while there are some (PastedStore).
        let recover = NSMenuItem(title: L("Recoverable pasted texts"), action: nil, keyEquivalent: "")
        recover.tag = PastedStore.menuTag
        recover.isHidden = true
        let recoverMenu = NSMenu(title: L("Recoverable pasted texts"))
        let show = recoverMenu.addItem(withTitle: L("Show in Finder"), action: #selector(PastedStore.showOrphans(_:)), keyEquivalent: "")
        show.target = PastedStore.shared
        let trash = recoverMenu.addItem(withTitle: L("Move to the Trash"), action: #selector(PastedStore.trashOrphans(_:)), keyEquivalent: "")
        trash.target = PastedStore.shared
        recover.submenu = recoverMenu
        m.addItem(recover)
        m.delegate = PastedStore.shared
        m.addItem(.separator())
        add(.save, to: m)
        add(.saveLeft, to: m)
        add(.saveRight, to: m)
        m.addItem(.separator())
        add(.saveComparison, to: m)
        add(.saveComparisonAs, to: m)
        add(.exportPackage, to: m)
        add(.revert, to: m)
        m.addItem(.separator())
        m.addItem(withTitle: L("Load test files"), action: #selector(AppController.loadTestFiles(_:)), keyEquivalent: "")
        m.addItem(.separator())
        // Difform's own close commands: with NSWindow.performClose macOS retitled the item itself
        // ('Chiudi finestra', 'Chiudi pannello'); these say 'Close the tab' or 'Close the window'.
        m.addItem(withTitle: L("Close the window"), action: #selector(AppController.closeCurrent(_:)), keyEquivalent: "w")
        let whole = m.addItem(withTitle: L("Close the window"), action: #selector(AppController.closeWholeWindow(_:)), keyEquivalent: "w")
        whole.keyEquivalentModifierMask = [.command, .shift]
        return m
    }

    private static func editMenu() -> NSMenu {
        let m = NSMenu(title: L("Edit"))
        m.delegate = AutoFillItems.shared
        m.addItem(withTitle: L("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = m.addItem(withTitle: L("Redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        m.addItem(.separator())
        m.addItem(withTitle: L("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        m.addItem(withTitle: L("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        m.addItem(withTitle: L("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        m.addItem(withTitle: L("Select all"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        m.addItem(.separator())
        add(.find, to: m)
        add(.findNext, to: m)
        add(.findPrevious, to: m)
        m.addItem(.separator())
        add(.sortLines, to: m)
        return m
    }

    private static func viewMenu() -> NSMenu {
        let m = NSMenu(title: L("View"))
        add(.sideBySide, to: m)
        add(.unified, to: m)
        m.addItem(.separator())
        add(.ignoreWhitespace, to: m)
        add(.lineByLine, to: m)
        add(.wrapLines, to: m)
        add(.collapseUnchanged, to: m)
        add(.showInvisibles, to: m)
        m.addItem(.separator())
        add(.biggerText, to: m)
        add(.smallerText, to: m)
        m.addItem(.separator())
        add(.cycleTheme, to: m)
        // The language: an easter egg, only its shortcut (⇧⌘L) works, with no visible item.
        add(.switchLanguage, to: m)
        commandItems[.switchLanguage]?.isHidden = true
        commandItems[.switchLanguage]?.allowsKeyEquivalentWhenHidden = true
        m.addItem(.separator())
        let full = m.addItem(withTitle: L("Enter full screen"), action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        full.keyEquivalentModifierMask = [.command, .control]
        return m
    }

    private static func navigateMenu() -> NSMenu {
        let m = NSMenu(title: L("Navigate"))
        add(.previousChange, to: m)
        add(.nextChange, to: m)
        add(.previousNote, to: m)
        add(.nextNote, to: m)
        add(.wrapAround, to: m)
        m.addItem(.separator())
        add(.jumpToLine, to: m)
        add(.addNoteLeft, to: m)
        add(.addNote, to: m)
        m.addItem(.separator())
        add(.swapSides, to: m)
        return m
    }

    private static func mergeMenu() -> NSMenu {
        let m = NSMenu(title: L("Merge"))
        add(.toggleLock, to: m)
        m.addItem(.separator())
        add(.copyToLeft, to: m)
        add(.copyToRight, to: m)
        m.addItem(.separator())
        add(.keepBothAThenB, to: m)
        add(.keepBothBThenA, to: m)
        m.addItem(.separator())
        add(.editLeft, to: m)
        add(.editRight, to: m)
        m.addItem(.separator())
        add(.editSelected, to: m)
        add(.editWholeFiles, to: m)
        return m
    }

    private static func windowMenu() -> NSMenu {
        let m = NSMenu(title: L("Window"))
        m.addItem(withTitle: L("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        m.addItem(withTitle: L("Zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: L("Show next tab"), action: #selector(NSWindow.selectNextTab(_:)), keyEquivalent: "")
        m.addItem(withTitle: L("Merge all windows"), action: #selector(NSWindow.mergeAllWindows(_:)), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: L("Bring all to front"), action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        return m
    }
}
