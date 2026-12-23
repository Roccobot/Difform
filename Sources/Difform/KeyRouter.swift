import AppKit

/// Finds shortcuts by the key pressed, before the menu does. The menu matches characters, so a
/// shortcut whose character needs other keys on some layouts (⌘\ on an Italian keyboard) or
/// keys the window uses itself (⌃⇥ moves between tabs) would never reach it.
@MainActor
enum KeyRouter {
    private static var monitor: Any?
    /// True while Settings records a new shortcut: then every key goes to the recorder.
    static var isRecording = false

    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            route(event) ? nil : event
        }
    }

    private static func route(_ event: NSEvent) -> Bool {
        if isRecording { return false }
        // Escape dismisses the overlay before it can cancel an edit underneath.
        if event.keyCode == 53,
           let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.recentsPanel != nil {
            c.hideRecents()
            return true
        }
        // ⌥⇥ and ⌥⇧⇥: the grid of open comparisons (Bivio-04); Esc closes it.
        let switcher = ComparisonSwitcher.shared
        let held = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if event.keyCode == 48, held == .option || held == [.option, .shift],
           switcher.press(backward: held.contains(.shift)) {
            return true
        }
        if switcher.isShowing {
            if event.keyCode == 53 { switcher.close() }
            return true
        }
        // While the tour is open its card has the keyboard, wherever the window's focus is (the
        // comparison under the card would take these keys otherwise): Tab and Shift-Tab move
        // between its buttons, Return, Enter and Space press the chosen one (Next at every step).
        if let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.model.tourStep != nil {
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if event.keyCode == 48, mods.isEmpty || mods == .shift {
                c.model.moveTourFocus(backward: mods == .shift)
                return true
            }
            if [36, 76, 49].contains(event.keyCode), mods.isEmpty {
                c.model.pressTourFocus()
                return true
            }
        }
        // In the search bar's fields (the owner's 1.9.0 notes, 03): Return and Enter go to the
        // next result, ⇧ to the previous one, without the field ending its editing, which made it
        // blink at every press; Esc closes the search and gives the keyboard back to the document,
        // in every mode.
        if let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.model.findVisible, c.model.findTyping,
           (event.window ?? NSApp.keyWindow)?.firstResponder is NSTextView {
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if [36, 76].contains(event.keyCode), mods.isEmpty || mods == .shift {
                c.model.findNext(backwards: mods == .shift)
                return true
            }
            if event.keyCode == 53, mods.isEmpty {
                c.model.closeFind()
                return true
            }
        }
        // In the agent chat's field ⇧↩ starts a new line where the caret is (↩ sends), and ⌘↩
        // and ⇧⌘↩ do nothing: the editors they open would take the keyboard away mid-sentence.
        if let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.model.agentChat.isOpen, c.model.chatTyping,
           let field = (event.window ?? NSApp.keyWindow)?.firstResponder as? NSTextView,
           [36, 76].contains(event.keyCode) {
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if mods == .shift {
                field.insertNewlineIgnoringFieldEditor(nil)
                return true
            }
            if mods.contains(.command) { return true }
        }
        // ⌘V on the start screen (the owner's 1.13.0 request): the paste field pastes on its side,
        // anywhere else a text or files copied in the Finder go where PastedTexts says. Caught here
        // so it never depends on which view of the window holds the keyboard; text fields keep it.
        if event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "v",
           let window = event.window ?? NSApp.keyWindow,
           let c = window.windowController as? ComparisonWindowController, c.model.isStartScreen {
            if let field = window.firstResponder as? PasteTargetView, field.isEngaged {
                field.paste(nil)
                return true
            }
            if !(window.firstResponder is NSTextView) {
                c.paste(nil)
                return true
            }
        }
        let store = ShortcutStore.shared
        let editingText = NSApp.keyWindow?.firstResponder is NSTextView
        // An open editor answers Esc (cancel) and ⌘↩ (apply) even when the keyboard is elsewhere
        // in the window, for instance after a click on another row or on the toolbar. Other text
        // fields (Find) keep their own Esc.
        if let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.model.editing != nil || c.model.fullDraft != nil {
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let responder = (event.window ?? NSApp.keyWindow)?.firstResponder
            let inOtherText = responder is NSTextView && !(responder is PlainTextEditor.KeyTextView)
            if event.keyCode == 53, mods.isEmpty, !inOtherText {
                if c.model.fullDraft != nil { c.model.cancelFullEditing() } else { c.model.cancelEditing() }
                return true
            }
            if event.keyCode == 36, mods == .command, c.model.editing != nil, !inOtherText {
                c.model.finishEditing(text: c.model.editingText)
                return true
            }
            // In the whole-file editors the shortcuts with ⌃ copy the difference under the caret
            // and move between differences (G, Scorciatoie-01); with ⌘ alone the arrows keep
            // moving the caret.
            if c.model.fullDraft != nil, responder is PlainTextEditor.KeyTextView, mods.contains(.control) {
                let actions: [(CommandID, () -> Void)] = [
                    (.copyToLeft, { c.model.copyInFullDraft(toLeft: true) }),
                    (.copyToRight, { c.model.copyInFullDraft(toLeft: false) }),
                    (.previousChange, { c.model.goToFullDifference(forward: false) }),
                    (.nextChange, { c.model.goToFullDifference(forward: true) }),
                ]
                for (command, action) in actions {
                    for slot in 0...1 where store.shortcut(for: command, slot: slot)?.matches(event) == true {
                        action()
                        return true
                    }
                }
            }
        }
        // ↑ and ↓ alone move between differences, like ⌘↑ and ⌘↓, while no text has the keyboard.
        if !editingText, event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
           event.keyCode == 125 || event.keyCode == 126,
           let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.model.textComparison != nil, c.model.editing == nil, c.model.fullDraft == nil {
            if event.keyCode == 125 { c.model.nextChange() } else { c.model.previousChange() }
            return true
        }
        // In a folder comparison ↑ and ↓ move in the list, → and ← open and close a folder, ↩ opens
        // the pair, while no text (the name filter) has the keyboard.
        if !editingText, event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
           let key: ComparisonModel.FolderKey = [125: .down, 126: .up, 124: .expand, 123: .collapse, 36: .open, 76: .open][event.keyCode],
           let c = (event.window ?? NSApp.keyWindow)?.windowController as? ComparisonWindowController,
           c.model.folderComparison != nil, c.window?.attachedSheet == nil {
            c.model.folderKeys.send(key)
            return true
        }
        for command in CommandID.allCases {
            for slot in 0...1 {
                guard let shortcut = store.shortcut(for: command, slot: slot), shortcut.matches(event) else { continue }
                // In a text field, plain arrows with ⌘ keep moving the caret.
                if editingText && shortcut.physicalKey.map({ (123...126).contains($0) }) == true { return false }
                let item = MainMenu.item(for: command, slot: slot)
                guard let target = target(for: command.selector, window: event.window, from: item) else { return false }
                if let item, let validator = target as? NSMenuItemValidation, !validator.validateMenuItem(item) {
                    // On the sample files Save is off, and its shortcut says why (the owner's
                    // 1.10.0 notes, A).
                    if command == .save, let c = target as? ComparisonWindowController, c.model.holdsSamples, c.model.editing == nil {
                        c.model.refuseSampleSave()
                        return true
                    }
                    return false
                }
                return NSApp.sendAction(command.selector, to: target, from: item)
            }
        }
        return false
    }

    /// Who answers an action: the usual responder chain of the key window, or, when the app
    /// isn't the active one, the chain of the window the key went to.
    private static func target(for action: Selector, window: NSWindow?, from item: NSMenuItem?) -> AnyObject? {
        if let t = NSApp.target(forAction: action, to: nil, from: item) as AnyObject? { return t }
        guard let window else { return nil }
        var responder: NSResponder? = window.firstResponder
        while let r = responder {
            if r.responds(to: action) { return r }
            responder = r.nextResponder
        }
        if let d = window.delegate as? NSObject, d.responds(to: action) { return d }
        if let c = window.windowController, c.responds(to: action) { return c }
        if let d = NSApp.delegate as? NSObject, d.responds(to: action) { return d }
        return nil
    }
}
