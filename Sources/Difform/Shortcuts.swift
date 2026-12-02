import AppKit
import SwiftUI

/// A key plus modifiers, stored as text so it survives in UserDefaults.
struct Shortcut: Codable, Equatable, Hashable {
    /// The key equivalent as AppKit expects it (a character, or an arrow function key).
    var key: String
    var modifiers: UInt
    /// The physical key, when known. It lets a shortcut work on keyboards where its
    /// character needs other keys (\\ on an Italian keyboard is at the ù key's place).
    var keyCode: UInt16? = nil

    static func == (a: Shortcut, b: Shortcut) -> Bool { a.key == b.key && a.flags == b.flags }
    func hash(into h: inout Hasher) { h.combine(key); h.combine(flags.rawValue) }

    /// Physical keys of the default shortcuts whose character isn't on every keyboard.
    static let usKeyCodes: [String: UInt16] = ["\\": 42, "\t": 48, "\r": 36]

    var physicalKey: UInt16? {
        if let keyCode { return keyCode }
        if let code = Shortcut.usKeyCodes[key] { return code }
        guard let scalar = key.unicodeScalars.first else { return nil }
        switch Int(scalar.value) {
        case NSLeftArrowFunctionKey: return 123
        case NSRightArrowFunctionKey: return 124
        case NSDownArrowFunctionKey: return 125
        case NSUpArrowFunctionKey: return 126
        default: return nil
        }
    }

    func matches(_ event: NSEvent) -> Bool {
        let f = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard f == flags else { return false }
        if let code = physicalKey, code == event.keyCode { return true }
        let chars = event.charactersIgnoringModifiers ?? ""
        return chars == key || chars.lowercased() == key
    }

    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers).intersection([.command, .option, .control, .shift]) }

    var display: String {
        var s = ""
        if flags.contains(.control) { s += "⌃" }
        if flags.contains(.option) { s += "⌥" }
        if flags.contains(.shift) { s += "⇧" }
        if flags.contains(.command) { s += "⌘" }
        return s + Shortcut.keyName(key)
    }

    static func keyName(_ key: String) -> String {
        guard let scalar = key.unicodeScalars.first else { return "" }
        switch Int(scalar.value) {
        case NSUpArrowFunctionKey: return "↑"
        case NSDownArrowFunctionKey: return "↓"
        case NSLeftArrowFunctionKey: return "←"
        case NSRightArrowFunctionKey: return "→"
        case NSPageUpFunctionKey: return "⇞"
        case NSPageDownFunctionKey: return "⇟"
        case NSHomeFunctionKey: return "↖"
        case NSEndFunctionKey: return "↘"
        case 0x0D, 0x03: return "↩"
        case 0x09: return "⇥"
        case 0x20: return L("Space")
        case 0x1B: return "⎋"
        case 0x08, 0x7F: return "⌫"
        case NSF1FunctionKey...NSF12FunctionKey: return "F\(Int(scalar.value) - NSF1FunctionKey + 1)"
        default: return key.uppercased()
        }
    }

    static func arrow(_ code: Int) -> String { String(UnicodeScalar(UInt32(code)).map(Character.init) ?? " ") }

    /// Reads a key press. Shifted letters are stored in lower case with the shift flag.
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard let chars = event.charactersIgnoringModifiers, !chars.isEmpty else { return nil }
        var key = chars
        if let scalar = chars.unicodeScalars.first, scalar.properties.isAlphabetic { key = chars.lowercased() }
        // A shortcut without ⌘, ⌃ or ⌥ would steal ordinary typing; function keys are the exception.
        let isFunctionKey = (chars.unicodeScalars.first.map { $0.value >= 0xF700 && $0.value <= 0xF8FF }) ?? false
        if !isFunctionKey && flags.intersection([.command, .control, .option]).isEmpty { return nil }
        self.key = key
        self.modifiers = flags.rawValue
        self.keyCode = event.keyCode
    }

    init(_ key: String, _ flags: NSEvent.ModifierFlags) {
        self.key = key
        self.modifiers = flags.rawValue
    }
}

/// Commands that can get a custom shortcut, with their default shortcuts.
enum CommandID: String, CaseIterable, Identifiable {
    case newComparison, openFiles, nextChange, previousChange, nextNote, previousNote, swapSides, jumpToLine, addNoteLeft, addNote
    case find, findNext, findPrevious
    case sideBySide, unified, ignoreWhitespace, lineByLine, wrapLines, collapseUnchanged, showInvisibles
    case biggerText, smallerText, wrapAround
    case cycleTheme, switchLanguage
    case toggleLock, copyToLeft, copyToRight, keepBothAThenB, keepBothBThenA, editLeft, editRight, editSelected, editWholeFiles, sortLines, save, saveLeft, saveRight, saveComparison, saveComparisonAs, exportPackage, revert

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newComparison: return L("New comparison")
        case .openFiles: return L("Open…")
        case .nextChange: return L("Next difference")
        case .previousChange: return L("Previous difference")
        case .nextNote: return L("Next note")
        case .previousNote: return L("Previous note")
        case .swapSides: return L("Swap A and B")
        case .jumpToLine: return L("Go to line…")
        case .addNoteLeft: return L("Add a note on A")
        case .addNote: return L("Add a note on B")
        case .find: return L("Find…")
        case .findNext: return L("Find next")
        case .findPrevious: return L("Find previous")
        case .sideBySide: return L("Side by side")
        case .unified: return L("Unified")
        case .ignoreWhitespace: return L("Ignore whitespace differences")
        case .lineByLine: return L("Line-by-line comparison")
        case .wrapLines: return L("Wrap lines")
        case .collapseUnchanged: return L("Collapse unchanged lines")
        case .showInvisibles: return L("Show invisible characters")
        case .biggerText: return L("Bigger text")
        case .smallerText: return L("Smaller text")
        case .wrapAround: return L("Wrap around")
        case .cycleTheme: return L("Change theme")
        case .switchLanguage: return L("English or macOS language")
        case .toggleLock: return L("Change editing mode")
        case .copyToLeft: return L("Copy to A")
        case .copyToRight: return L("Copy to B")
        case .keepBothAThenB: return L("Keep both (A then B)")
        case .keepBothBThenA: return L("Keep both (B then A)")
        case .editLeft: return L("Edit A")
        case .editRight: return L("Edit B")
        case .sortLines: return L("Sort selected lines")
        case .editSelected: return L("Guided editing of the selected difference")
        case .editWholeFiles: return L("Free editing")
        case .save: return L("Save")
        case .saveLeft: return L("Save A")
        case .saveRight: return L("Save B")
        case .saveComparison: return L("Save comparison…")
        case .saveComparisonAs: return L("Save comparison as…")
        case .exportPackage: return L("Export files…")
        case .revert: return L("Revert to saved")
        }
    }

    var selector: Selector {
        switch self {
        case .newComparison: return #selector(AppController.newComparison(_:))
        case .openFiles: return #selector(AppController.openDocument(_:))
        case .nextChange: return #selector(ComparisonWindowController.nextChange(_:))
        case .previousChange: return #selector(ComparisonWindowController.previousChange(_:))
        case .nextNote: return #selector(ComparisonWindowController.nextNote(_:))
        case .previousNote: return #selector(ComparisonWindowController.previousNote(_:))
        case .swapSides: return #selector(ComparisonWindowController.swapSides(_:))
        case .jumpToLine: return #selector(ComparisonWindowController.jumpToLine(_:))
        case .addNoteLeft: return #selector(ComparisonWindowController.addNoteLeft(_:))
        case .addNote: return #selector(ComparisonWindowController.addNote(_:))
        case .find: return #selector(ComparisonWindowController.showFind(_:))
        case .findNext: return #selector(ComparisonWindowController.findNextMatch(_:))
        case .findPrevious: return #selector(ComparisonWindowController.findPreviousMatch(_:))
        case .sideBySide: return #selector(AppController.setSideBySide(_:))
        case .unified: return #selector(AppController.setUnified(_:))
        case .ignoreWhitespace: return #selector(AppController.toggleIgnoreWhitespace(_:))
        case .lineByLine: return #selector(AppController.toggleLineByLine(_:))
        case .wrapLines: return #selector(AppController.toggleWrapLines(_:))
        case .collapseUnchanged: return #selector(AppController.toggleCollapseUnchanged(_:))
        case .showInvisibles: return #selector(AppController.toggleInvisibles(_:))
        case .biggerText: return #selector(AppController.biggerText(_:))
        case .smallerText: return #selector(AppController.smallerText(_:))
        case .wrapAround: return #selector(AppController.toggleWrapAround(_:))
        case .cycleTheme: return #selector(AppController.cycleTheme(_:))
        case .switchLanguage: return #selector(AppController.switchLanguage(_:))
        case .toggleLock: return #selector(ComparisonWindowController.toggleEditingLock(_:))
        case .copyToLeft: return #selector(ComparisonWindowController.copyToLeft(_:))
        case .copyToRight: return #selector(ComparisonWindowController.copyToRight(_:))
        case .keepBothAThenB: return #selector(ComparisonWindowController.keepBothAThenB(_:))
        case .keepBothBThenA: return #selector(ComparisonWindowController.keepBothBThenA(_:))
        case .editLeft: return #selector(ComparisonWindowController.editLeft(_:))
        case .editRight: return #selector(ComparisonWindowController.editRight(_:))
        // Reaches the editor that has the keyboard, through the responder chain.
        case .sortLines: return #selector(PlainTextEditor.KeyTextView.sortSelectedLines(_:))
        case .editSelected: return #selector(ComparisonWindowController.editSelectedFromKeyboard(_:))
        case .editWholeFiles: return #selector(ComparisonWindowController.editWholeFiles(_:))
        case .save: return #selector(ComparisonWindowController.saveDocument(_:))
        case .saveLeft: return #selector(ComparisonWindowController.saveLeft(_:))
        case .saveRight: return #selector(ComparisonWindowController.saveRight(_:))
        case .saveComparison: return #selector(ComparisonWindowController.saveComparison(_:))
        case .saveComparisonAs: return #selector(ComparisonWindowController.saveComparisonAs(_:))
        case .exportPackage: return #selector(ComparisonWindowController.exportPackage(_:))
        case .revert: return #selector(ComparisonWindowController.revertDocumentToSaved(_:))
        }
    }

    var defaultShortcut: Shortcut? {
        let up = Shortcut.arrow(NSUpArrowFunctionKey), down = Shortcut.arrow(NSDownArrowFunctionKey)
        let leftArrow = Shortcut.arrow(NSLeftArrowFunctionKey), rightArrow = Shortcut.arrow(NSRightArrowFunctionKey)
        switch self {
        case .newComparison: return Shortcut("n", .command)
        // ⌘O adds a note on A, beside ⌘P on B (the owner's choice Nota-02), so Open takes ⇧⌘O.
        case .openFiles: return Shortcut("o", [.command, .shift])
        case .nextChange: return Shortcut(down, .command)
        case .previousChange: return Shortcut(up, .command)
        // From one note to the next, like the differences with ⌥ added (Naviga-01).
        case .nextNote: return Shortcut(down, [.command, .option])
        case .previousNote: return Shortcut(up, [.command, .option])
        case .swapSides: return Shortcut("\\", .command)
        case .jumpToLine: return Shortcut("l", .command)
        case .addNoteLeft: return Shortcut("o", .command)
        case .addNote: return Shortcut("p", .command)
        case .find: return Shortcut("f", .command)
        case .findNext: return Shortcut("g", .command)
        case .findPrevious: return Shortcut("g", [.command, .shift])
        case .sideBySide: return Shortcut("1", .command)
        case .unified: return Shortcut("2", .command)
        case .biggerText: return Shortcut("+", .command)
        case .smallerText: return Shortcut("-", .command)
        // ⌘T opens a new comparison, like ⌘N (Bivio-18), so the theme takes ⇧⌘T.
        case .cycleTheme: return Shortcut("t", [.command, .shift])
        // ⌘L already goes to a line, so the language takes ⇧⌘L.
        case .switchLanguage: return Shortcut("l", [.command, .shift])
        case .copyToLeft: return Shortcut(leftArrow, .command)
        case .copyToRight: return Shortcut(rightArrow, .command)
        case .save: return Shortcut("s", .command)
        // ⌘1 and ⌘2 choose the view, so the sides take ⌥⌘1 and ⌥⌘2.
        case .saveLeft: return Shortcut("1", [.command, .option])
        case .saveRight: return Shortcut("2", [.command, .option])
        case .saveComparison: return Shortcut("s", [.command, .shift])
        case .saveComparisonAs: return Shortcut("s", [.command, .shift, .option])
        case .exportPackage: return Shortcut("e", .command)
        case .sortLines: return Shortcut("\r", [.command, .control])
        // ⌘↩ edits the selected difference and confirms it, ⇧⌘↩ opens free editing (the owner's
        // 1.6.2 round, F: the other way round until 1.6.2).
        case .editSelected: return Shortcut("\r", .command)
        case .editWholeFiles: return Shortcut("\r", [.command, .shift])
        default: return nil
        }
    }

    /// A second shortcut that works too.
    var defaultAlternate: Shortcut? {
        switch self {
        // On keyboards where \ needs several keys (Italian, for one), ⌃⇥ swaps too.
        case .swapSides: return Shortcut("\t", .control)
        // ⌘T, the new tab of every Mac app: a new panel with the panels on, else a new window.
        case .newComparison: return Shortcut("t", .command)
        // Save A and save B by their letters too (the owner's 1.7.0 screen test).
        case .saveLeft: return Shortcut("a", [.command, .option])
        case .saveRight: return Shortcut("b", [.command, .option])
        // In free editing ⌘, ⌥ and ⇧ with the arrows move the caret and the selection, so ⌃⌘ is
        // the modifier of the free editing commands: copying a difference to A or B, and moving
        // to the previous or next one (the owner's 1.7.0 screen test, Scorciatoie-01). ⌃ alone
        // with the arrows belongs to Mission Control.
        case .copyToLeft: return Shortcut(Shortcut.arrow(NSLeftArrowFunctionKey), [.control, .command])
        case .copyToRight: return Shortcut(Shortcut.arrow(NSRightArrowFunctionKey), [.control, .command])
        case .previousChange: return Shortcut(Shortcut.arrow(NSUpArrowFunctionKey), [.control, .command])
        case .nextChange: return Shortcut(Shortcut.arrow(NSDownArrowFunctionKey), [.control, .command])
        default: return nil
        }
    }

    func defaultShortcut(slot: Int) -> Shortcut? { slot == 0 ? defaultShortcut : defaultAlternate }
}

/// The shortcuts in use: the defaults, with the user's changes on top. Every command has a
/// main shortcut (slot 0) and an alternate one (slot 1); both work.
@MainActor
final class ShortcutStore: ObservableObject {
    static let shared = ShortcutStore()
    private let key = "customShortcuts"

    /// Only the shortcuts the user changed, by "command" or "command#2". nil means none.
    @Published private(set) var overrides: [String: Shortcut?] = [:]

    private init() {
        if let data = AppDefaults.store.data(forKey: key),
           let decoded = try? JSONDecoder().decode([String: Shortcut?].self, from: data) {
            overrides = decoded
        }
    }

    private func key(_ command: CommandID, _ slot: Int) -> String { slot == 0 ? command.rawValue : command.rawValue + "#2" }

    func shortcut(for command: CommandID, slot: Int = 0) -> Shortcut? {
        if let custom = overrides[key(command, slot)] { return custom }
        return command.defaultShortcut(slot: slot)
    }

    func isCustom(_ command: CommandID, slot: Int = 0) -> Bool { overrides[key(command, slot)] != nil }

    /// Sets a shortcut; any other place that had it loses it, and that command is returned.
    @discardableResult
    func set(_ shortcut: Shortcut?, for command: CommandID, slot: Int = 0) -> CommandID? {
        var taken: CommandID? = nil
        if let shortcut {
            for other in CommandID.allCases {
                for otherSlot in 0...1 where !(other == command && otherSlot == slot) && self.shortcut(for: other, slot: otherSlot) == shortcut {
                    overrides[key(other, otherSlot)] = .some(nil)
                    if other != command { taken = other }
                }
            }
        }
        if shortcut == command.defaultShortcut(slot: slot) { overrides.removeValue(forKey: key(command, slot)) }
        else { overrides[key(command, slot)] = .some(shortcut) }
        save()
        return taken
    }

    /// Exchanges every shortcut of two commands (used for ⌘← and ⌘→).
    func swap(_ a: CommandID, _ b: CommandID) {
        for slot in 0...1 {
            let sa = shortcut(for: a, slot: slot), sb = shortcut(for: b, slot: slot)
            for (command, value) in [(a, sb), (b, sa)] {
                if value == command.defaultShortcut(slot: slot) { overrides.removeValue(forKey: key(command, slot)) }
                else { overrides[key(command, slot)] = .some(value) }
            }
        }
        save()
    }

    func resetAll() {
        overrides = [:]
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(overrides) { AppDefaults.store.set(data, forKey: key) }
        MainMenu.refreshShortcuts()
    }
}
