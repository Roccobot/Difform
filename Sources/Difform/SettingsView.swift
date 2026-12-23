import AppKit
import Combine
import SwiftUI

/// The open tab of Settings, shared by the toolbar's tab control and the page below it.
@MainActor
final class SettingsState: ObservableObject {
    static let shared = SettingsState()
    /// Checks can pick a tab with DIFFORM_SETTINGS_TAB.
    @Published var tab = ProcessInfo.processInfo.environment["DIFFORM_SETTINGS_TAB"] ?? "general"

    /// Both editions have an Integrations tab: the App Store edition's holds only the file associations (no agent connector, no command line).
    static var tabIDs: [String] {
        ["general", "theme", "text", "folders", "shortcuts", "integrations", "info"]
    }
    static var tabTitles: [String] {
        [L("General"), L("Colors"), L("Text"), L("Folders"), L("Shortcuts"), L("Integrations"), L("Info")]
    }
}

/// The page of the open tab. The tabs themselves are in the window's toolbar, on Liquid Glass,
/// and the page scrolls under it.
struct SettingsView: View {
    @ObservedObject var state = SettingsState.shared

    var body: some View {
        Group {
            switch state.tab {
            case "theme": ThemeSettings()
            case "text": TextSettings()
            case "folders": FolderSettings()
            case "shortcuts": ShortcutSettings()
            case "integrations": IntegrationSettings()
            case "info": ScrollView { AboutView().frame(maxWidth: .infinity) }
            default: GeneralSettings()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .buttonStyle(.app)
        .tint(Theme.accent)
        .frame(minWidth: 640, minHeight: 500)
    }
}

/// The Settings window's toolbar: one native group of tabs in the middle, drawn by macOS in
/// Liquid Glass.
@MainActor
final class SettingsToolbar: NSObject, NSToolbarDelegate {
    static let tabsID = NSToolbarItem.Identifier("settings.tabs")
    private var cancellable: AnyCancellable?

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [Self.tabsID] }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [Self.tabsID] }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let titles = SettingsState.tabTitles
        let control = NSSegmentedControl(labels: titles, trackingMode: .selectOne, target: self, action: #selector(tabChosen(_:)))
        control.segmentDistribution = .fit
        control.controlSize = .large
        for i in titles.indices { control.setWidth(0, forSegment: i) }
        control.selectedSegment = SettingsState.tabIDs.firstIndex(of: SettingsState.shared.tab) ?? 0
        let item = NSToolbarItem(itemIdentifier: id)
        item.view = control
        item.label = L("Settings")
        cancellable = SettingsState.shared.$tab.sink { [weak control] tab in
            control?.selectedSegment = SettingsState.tabIDs.firstIndex(of: tab) ?? 0
        }
        return item
    }

    @objc func tabChosen(_ sender: NSSegmentedControl) {
        let i = sender.selectedSegment
        if i >= 0 && i < SettingsState.tabIDs.count { SettingsState.shared.tab = SettingsState.tabIDs[i] }
    }
}

struct GeneralSettings: View {
    @ObservedObject var prefs = Prefs.shared
    var body: some View {
        Form {
            Section {
                // The language has no setting here: its shortcut (⇧⌘L) is an easter egg.
                RoomyPicker(title: L("Appearance"), selection: $prefs.appearance,
                            options: AppearanceChoice.allCases.map { ($0, $0.title) })
            }
            Section {
                RoomyPicker(title: L("Minimap"), selection: $prefs.minimapPosition,
                            options: MinimapPosition.allCases.map { ($0, $0.title) },
                            description: L("The minimap shows every difference of the text at a glance."))
                RoomyPicker(title: L("View for text files"), selection: $prefs.viewMode,
                            options: ViewMode.allCases.map { ($0, $0.title) })
            }
            Section {
                // The menu is centered on the whole block, title and note (a picker's own label puts
                // it level with the title only).
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("Opening as A / B"))
                        KeyCaps.text(L("Sets which file opens as A (on the left) when two documents are loaded together by dragging them onto the window or the icon. `Date` means the older file; `Name` the first in alphabetical order, `Size` the smaller file. It is only the first view: the two files can swap places at any time with the `⇆` button or with `⌘\\`."), boxed: false)
                            .font(.callout)
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    Picker(L("Opening as A / B"), selection: $prefs.abAssignment) {
                        ForEach(ABAssignment.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                    .tint(Theme.secondaryText)
                }
            }
            Section {
                // One row for the two menus: no separator between them.
                VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("Dragging more than two files"))
                        Text(L("Difform is made to compare pairs of items. Choose whether you'd rather get just a notice when you drag more files (the default) or want the first two documents loaded as A and B and the others left out."))
                            .font(.callout)
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    Picker(L("Dragging more than two files"), selection: $prefs.multiDrop) {
                        ForEach(MultiDrop.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                    .tint(Theme.secondaryText)
                }
                // Which two: only while the first two are loaded.
                if prefs.multiDrop == .firstTwo {
                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 3) {
                            KeyCaps.text(L("`Selection`: the first two as the Finder hands them over. `Name`: the first two in alphabetical order. `Date`: the two modified most recently. Either way the A / B choice then places them."), boxed: false)
                                .font(.callout)
                                .foregroundStyle(Theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 12)
                        Picker(L("Which files to load"), selection: $prefs.multiDropPick) {
                            ForEach(MultiDropPick.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize()
                        .tint(Theme.secondaryText)
                    }
                }
                }
            }
            Section {
                SettingToggle(title: L("Open comparisons as tabs"), isOn: $prefs.preferTabs)
                SettingToggle(title: L("Open pasted texts in 'Free editing'"),
                              note: L("When at least one side is a pasted text, the comparison opens ready to be edited."),
                              isOn: $prefs.openPastedInFreeEditing)
                SettingToggle(title: L("Wrap around after the last difference"), isOn: $prefs.wrapAround)
                SettingToggle(title: L("Line-by-line comparison"),
                              note: L("Every changed line is a difference of its own: three changed lines in a row count as three."),
                              isOn: $prefs.lineByLine)
            }
            Section {
                // The name on the person's notes (Bivio-05).
                TextField(text: $prefs.noteName, prompt: Text(L("User"))) {
                    Text(L("Your name on notes"))
                    Text(L("Shown on the notes you add to a comparison.")).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct TextSettings: View {
    @ObservedObject var prefs = Prefs.shared
    @State private var fonts: [String] = []

    var body: some View {
        Form {
            Section {
                RoomyPicker(title: L("Font"), selection: $prefs.fontName,
                            options: [("", L("System")), (Prefs.monospacedFontTag, L("System monospaced"))] + fonts.map { ($0, $0) })
                SettingRow(title: L("Size (points)")) {
                    NumberField(title: L("Size (points)"), value: Binding(get: { Int(prefs.fontSize) }, set: { prefs.fontSize = Double($0) }),
                                range: 8...72)
                }
                SettingRow(title: L("Tab width (number of spaces)")) {
                    NumberField(title: L("Tab width (number of spaces)"), value: $prefs.tabWidth, range: 1...16)
                }
            }
            Section {
                // The note breaks after the first sentence, so each rule reads on its own line.
                SettingToggle(title: L("Ignore whitespace differences"),
                              note: L("Spaces and tabs at the start and end of each line don't count as differences.") + "\n"
                                  + L("Spaces inside a line always count."),
                              isOn: $prefs.ignoreWhitespace)
                SettingToggle(title: L("Wrap lines"), isOn: $prefs.wrapLines)
                SettingToggle(title: L("Show invisible characters in differences"), isOn: $prefs.showInvisibles)
            }
            Section {
                SettingToggle(title: L("Highlight syntax"),
                              note: L("Available for: HTML, XML, CSS, JSON, JavaScript, Python, Swift, Kotlin, Markdown,") + "\n"
                                  + L("YAML, TOML, INI, CSV, SRT, ASS, plist."),
                              isOn: $prefs.syntaxColors)
            }
            Section {
                SettingToggle(title: L("Collapse unchanged lines"), isOn: $prefs.collapseUnchanged)
                SettingRow(title: L("Lines visible before and after each difference")) {
                    NumberField(title: L("Lines visible before and after each difference"), value: $prefs.contextLines, range: 0...20)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            fonts = NSFontManager.shared.availableFontFamilies
        }
    }
}

struct FolderSettings: View {
    @ObservedObject var prefs = Prefs.shared
    var body: some View {
        Form {
            Section {
                SettingToggle(title: L("Include hidden files and folders"), isOn: $prefs.includeHiddenFiles)
                SettingToggle(title: L("Show the contents of folders with differences"), isOn: $prefs.expandChangedFolders)
            }
            Section {
                SettingRow(title: L("Skip large files"),
                           note: L("Set a limit above which two files of exactly the same size in bytes count as identical. Speeds up comparing folders by not reading heavy files (often videos). Set it to zero to read every file in full.")) {
                    NumberField(title: L("Skip large files"), value: $prefs.largeFileLimitMB, range: 0...100_000, step: 50, width: 64, unit: "MB")
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// One setting: its title, an optional note below, and the control at the right, centered on
/// the whole block (the native toggle row aligns it with the first line only).
struct SettingRow<Control: View>: View {
    let title: String
    var note: String? = nil
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                if let note {
                    Text(note)
                        .font(.callout)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control()
        }
    }
}

/// A native switch in a setting row.
struct SettingToggle: View {
    let title: String
    var note: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, note: note) {
            Toggle(title, isOn: $isOn).toggleStyle(.switch).labelsHidden()
        }
    }
}

struct ShortcutSettings: View {
    @ObservedObject var store = ShortcutStore.shared
    @State private var message: String?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    // The language's shortcut stays out of the list: it is an easter egg.
                    ForEach(CommandID.allCases.filter { $0 != .switchLanguage }) { command in
                        HStack {
                            Text(command.title)
                            Spacer()
                            ShortcutRecorder(command: command) { taken in
                                message = taken.map { LF("'%@' no longer has a shortcut.", $0.title) }
                            }
                            .tip(L("Main shortcut"))
                            ShortcutRecorder(command: command, slot: 1) { taken in
                                message = taken.map { LF("'%@' no longer has a shortcut.", $0.title) }
                            }
                            .tip(L("Alternate shortcut: works together with the main one"))
                        }
                    }
                } header: {
                    Text(L("Click a shortcut, then press the new keys. Esc cancels, Delete removes the shortcut."))
                        .font(.callout).foregroundStyle(Theme.secondaryText)
                }
            }
            .formStyle(.grouped)
            // The footer: the swap on the left, the reset on the right, both centered in the
            // space under the list; a note about a shortcut taken from another command between them.
            HStack {
                // Swaps the two merge directions at once, for people who think of them the other way.
                Button(LF("Swap '%@' and '%@'", CommandID.copyToLeft.title, CommandID.copyToRight.title)) {
                    store.swap(.copyToLeft, .copyToRight)
                    message = nil
                }
                .tip(L("Copy to A and Copy to B exchange their shortcuts"))
                Spacer()
                if let message { Text(message).font(.callout).foregroundStyle(Theme.secondaryText) }
                Spacer()
                Button(L("Restore default shortcuts")) { store.resetAll(); message = nil }
            }
            .padding(.horizontal, 20)
            .frame(height: 56)
        }
    }
}

/// A button that records the next key press as the command's shortcut.
struct ShortcutRecorder: View {
    let command: CommandID
    var slot: Int = 0
    let onConflict: (CommandID?) -> Void
    @ObservedObject var store = ShortcutStore.shared
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            recording ? stop() : start()
        } label: {
            Text(recording ? L("Press keys…") : (store.shortcut(for: command, slot: slot)?.display ?? (slot == 0 ? L("None") : "–")))
                .frame(minWidth: slot == 0 ? 90 : 70)
                .foregroundStyle(store.isCustom(command, slot: slot) ? Theme.accentText : (slot == 0 ? Color.primary : Theme.secondaryText))
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        KeyRouter.isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil }            // Esc
            if event.keyCode == 51 || event.keyCode == 117 {          // Delete
                onConflict(store.set(nil, for: command, slot: slot)); stop(); return nil
            }
            if let shortcut = Shortcut(event: event) {
                onConflict(store.set(shortcut, for: command, slot: slot))
                stop()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        recording = false
        KeyRouter.isRecording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

struct IntegrationSettings: View {
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        Form {
            // The App Store edition has no command line tool and no agent connector: its
            // Integrations tab holds only the file associations.
            if !Edition.isAppStore {
            Section(L("Command line")) {
                Text(L("The difform command opens comparisons from Terminal: 'difform a.txt b.txt', or two folders. With Git set up, 'git difftool' shows its changes here."))
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button(L("Install command line tool…")) { AppController.shared.installCommandLineTool(nil) }
                    Button(L("Set up Git…")) { AppController.shared.configureGit(nil) }
                }
            }
            Section(L("AI agents")) {
                // The note belongs to the switch, in the same row (no separator between them).
                SettingToggle(title: L("Let AI agents use Difform"),
                              note: L("An agent such as Claude Code can open comparisons, read the differences, move to a difference and leave notes under it. Everything it does shows in the window."),
                              isOn: $prefs.agentConnectorEnabled)
                CopyRow(title: L("Claude Code (paste in Terminal)"), text: Integration.claudeCodeCommand)
                CopyRow(title: L("Claude Code in agent mode with the integrated chat (paste in Terminal)"), text: Integration.claudeChannelCommand,
                        note: L("Only if your Anthropic account has the Channels feature turned on."))
                CopyRow(title: L("Other agents (MCP settings)"), text: Integration.mcpJSON)
            }
            }
            Section(L("File associations")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Check that .dre and .difform files are opened by Difform."))
                        .font(.callout)
                        .foregroundStyle(Theme.secondaryText)
                    Button(L("Check associations")) { AppController.shared.checkFileAssociations() }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct CopyRow: View {
    let title: String
    let text: String
    /// A line under the command, in the same row (no separator between them).
    var note: String? = nil
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.callout.weight(.medium))
                Spacer()
                Button(copied ? L("Copied") : L("Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    copied = true
                }
            }
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.surfaceHigh))
            if let note {
                Text(note).font(.callout).foregroundStyle(.secondary).padding(.top, 2)
            }
        }
    }
}

/// A native pop-up: the whole control opens the menu.
struct RoomyPicker<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(Value, String)]
    var description: String? = nil

    var body: some View {
        Picker(selection: $selection) {
            ForEach(options.indices, id: \.self) { i in
                Text(options[i].1).tag(options[i].0)
            }
        } label: {
            Text(title)
            if let description { Text(description).foregroundStyle(Theme.secondaryText) }
        }
        .pickerStyle(.menu)
        // The window's accent would color the value and the arrows green while the window is in
        // front; neutral grey, as macOS shows them when the window is behind, reads better.
        .tint(Theme.secondaryText)
    }
}

/// A number typed in its own field at the end of the row, with the arrows that change it just
/// before it. Typed values outside the range are brought back inside it.
struct NumberField: View {
    /// The setting's name, for VoiceOver: on screen it is at the start of the row.
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1
    var width: CGFloat = 40
    /// The unit, written just before the arrows (MB).
    var unit: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let unit { Text(unit).foregroundStyle(Theme.secondaryText).padding(.trailing, 2) }
            Stepper(title, value: $value, in: range, step: step).labelsHidden()
            TextField(title, value: Binding(get: { value }, set: { value = min(max($0, range.lowerBound), range.upperBound) }),
                      format: .number.grouping(.never))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: width)
        }
    }
}
