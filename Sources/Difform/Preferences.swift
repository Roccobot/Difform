import AppKit
import SwiftUI
import DifformCore

/// The interface language: English or Italian, chosen at launch from macOS or from Settings,
/// and switchable while the app runs.
enum Localization {
    nonisolated(unsafe) static var bundle: Bundle = .main
    nonisolated(unsafe) static var code: String = "en"

    static func systemCode() -> String {
        (Locale.preferredLanguages.first ?? "en").hasPrefix("it") ? "it" : "en"
    }

    static func use(_ code: String) {
        self.code = code
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"), let b = Bundle(path: path) {
            bundle = b
        } else {
            bundle = .main
        }
    }
}

func L(_ key: String) -> String {
    NSLocalizedString(key, tableName: nil, bundle: Localization.bundle, value: key, comment: "")
}

func LF(_ key: String, _ args: CVarArg...) -> String {
    String(format: L(key), arguments: args)
}

enum MinimapPosition: String, CaseIterable, Identifiable {
    case right, left, hidden
    var id: String { rawValue }
    var title: String {
        switch self {
        case .right: return L("On the right")
        case .left: return L("On the left")
        case .hidden: return L("Hidden")
        }
    }
}

/// Which of two files dropped together goes on the left (A). Only the first view: they can be
/// swapped at any time.
enum ABAssignment: String, CaseIterable, Identifiable {
    /// In this order in Settings: Date, Name, Size.
    case olderLeft, alphabeticalLeft, smallerLeft
    var id: String { rawValue }
    var title: String {
        switch self {
        case .olderLeft: return L("Date")
        case .alphabeticalLeft: return L("Name")
        case .smallerLeft: return L("Size")
        }
    }

    /// The two items in their order for this choice: A first, B second.
    func arrange(_ a: URL, _ b: URL) -> (URL, URL) {
        switch self {
        case .olderLeft:
            func date(_ u: URL) -> Date? { try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            if let da = date(a), let db = date(b), db < da { return (b, a) }
            return (a, b)
        case .alphabeticalLeft:
            return b.lastPathComponent.localizedStandardCompare(a.lastPathComponent) == .orderedAscending ? (b, a) : (a, b)
        case .smallerLeft:
            func size(_ u: URL) -> Int? { try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize }
            if let sa = size(a), let sb = size(b), sb < sa { return (b, a) }
            return (a, b)
        }
    }
}

/// What happens when more than two files are dropped at once.
enum MultiDrop: String, CaseIterable, Identifiable {
    case ignore, firstTwo
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ignore: return L("Ignore (with a notice)")
        case .firstTwo: return L("Load the first 2 files")
        }
    }
}

/// Which two of them are loaded with MultiDrop.firstTwo (then placed by the A and B choice).
enum MultiDropPick: String, CaseIterable, Identifiable {
    case selection, name, date
    var id: String { rawValue }
    var title: String {
        switch self {
        case .selection: return L("Selection")
        case .name: return L("Name")
        case .date: return L("Date")
        }
    }

    /// The two to keep: the first two as the Finder hands them over, the first two in
    /// alphabetical order, or the two modified most recently.
    func pick(_ urls: [URL]) -> [URL] {
        switch self {
        case .selection:
            return Array(urls.prefix(2))
        case .name:
            return Array(urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }.prefix(2))
        case .date:
            func date(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
            return Array(urls.sorted { date($0) > date($1) }.prefix(2))
        }
    }
}

enum ViewMode: String, CaseIterable, Identifiable {
    case blocks, unified
    var id: String { rawValue }
    var title: String { self == .blocks ? L("Side by side") : L("Unified") }
}

enum LanguageChoice: String, CaseIterable, Identifiable {
    case system, en, it
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return L("macOS language")
        case .en: return "English"
        case .it: return "Italiano"
        }
    }
    var code: String { self == .system ? Localization.systemCode() : rawValue }
}

enum AppearanceChoice: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return L("macOS theme")
        case .light: return L("Light theme")
        case .dark: return L("Dark theme")
        }
    }
}

/// Where the settings, recent pairs and shortcuts are kept: the app's own defaults, or for a
/// test instance (`DIFFORM_INSTANCE`) a domain of its own, so it never changes the user's.
enum AppDefaults {
    nonisolated(unsafe) static let store: UserDefaults =
        Instance.defaultsSuite(Instance.current).flatMap(UserDefaults.init(suiteName:)) ?? .standard
}

/// Every user setting, kept in UserDefaults, with its default.
@MainActor
final class Prefs: ObservableObject {
    static let shared = Prefs()
    private let d = AppDefaults.store

    @Published var minimapPosition: MinimapPosition { didSet { d.set(minimapPosition.rawValue, forKey: "minimapPosition") } }
    @Published var abAssignment: ABAssignment { didSet { d.set(abAssignment.rawValue, forKey: "abAssignment") } }
    @Published var multiDrop: MultiDrop { didSet { d.set(multiDrop.rawValue, forKey: "multiDrop") } }
    @Published var multiDropPick: MultiDropPick { didSet { d.set(multiDropPick.rawValue, forKey: "multiDropPick") } }
    @Published var viewMode: ViewMode { didSet { d.set(viewMode.rawValue, forKey: "viewMode") } }
    @Published var appearance: AppearanceChoice { didSet { d.set(appearance.rawValue, forKey: "appearance"); applyAppearance() } }
    @Published var fontName: String { didSet { d.set(fontName, forKey: "fontName") } }
    @Published var fontSize: Double { didSet { d.set(fontSize, forKey: "fontSize") } }
    /// The agent chat's width, set by dragging its edge (the owner's 1.7.0 screen test).
    @Published var chatWidth: Double { didSet { d.set(chatWidth, forKey: "chatWidth") } }
    @Published var ignoreWhitespace: Bool { didSet { d.set(ignoreWhitespace, forKey: "ignoreWhitespace") } }
    /// Each changed line is a difference of its own.
    @Published var lineByLine: Bool { didSet { d.set(lineByLine, forKey: "lineByLine") } }
    @Published var wrapLines: Bool { didSet { d.set(wrapLines, forKey: "wrapLines") } }
    @Published var collapseUnchanged: Bool { didSet { d.set(collapseUnchanged, forKey: "collapseUnchanged") } }
    @Published var contextLines: Int { didSet { d.set(contextLines, forKey: "contextLines") } }
    @Published var showInvisibles: Bool { didSet { d.set(showInvisibles, forKey: "showInvisibles") } }
    @Published var wrapAround: Bool { didSet { d.set(wrapAround, forKey: "wrapAround") } }
    @Published var tabWidth: Int { didSet { d.set(tabWidth, forKey: "tabWidth") } }
    @Published var includeHiddenFiles: Bool { didSet { d.set(includeHiddenFiles, forKey: "includeHiddenFiles") } }
    @Published var largeFileLimitMB: Int { didSet { d.set(largeFileLimitMB, forKey: "largeFileLimitMB") } }
    @Published var expandChangedFolders: Bool { didSet { d.set(expandChangedFolders, forKey: "expandChangedFolders") } }
    @Published var preferTabs: Bool { didSet { d.set(preferTabs, forKey: "preferTabs") } }
    /// A comparison with a pasted text on at least one side opens in free editing (the owner's
    /// 1.13.0 request, on by default).
    @Published var openPastedInFreeEditing: Bool { didSet { d.set(openPastedInFreeEditing, forKey: "openPastedInFreeEditing") } }
    /// The person's name on their notes (Bivio-05); empty means the default, 'User'.
    @Published var noteName: String { didSet { d.set(noteName, forKey: "noteName") } }
    var userName: String {
        let name = noteName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? L("User") : name
    }
    @Published var agentConnectorEnabled: Bool { didSet { d.set(agentConnectorEnabled, forKey: "agentConnectorEnabled") } }
    @Published var syntaxColors: Bool { didSet { d.set(syntaxColors, forKey: "syntaxColors") } }
    /// The highlight palette, and the intensity chosen for each palette.
    @Published var diffPalette: String {
        didSet { d.set(diffPalette, forKey: "diffPalette"); applyPalette() }
    }
    @Published var highlightIntensity: [String: Double] {
        didSet { d.set(highlightIntensity, forKey: "highlightIntensity"); applyPalette() }
    }
    static let intensityRange: ClosedRange<Double> = 0.3...1.6

    func intensity(for palette: String) -> Double { highlightIntensity[palette] ?? 1 }

    func applyPalette() {
        Theme.palette = DiffPalette.named(diffPalette)
        Theme.intensity = intensity(for: diffPalette)
    }

    @Published var language: LanguageChoice {
        didSet {
            d.set(language.rawValue, forKey: "language")
            Localization.use(language.code)
            languageRevision += 1
        }
    }
    /// Changes whenever the interface language changes, so views can rebuild their texts.
    @Published private(set) var languageRevision = 0

    private init() {
        d.register(defaults: [
            "minimapPosition": MinimapPosition.right.rawValue,
            "viewMode": ViewMode.blocks.rawValue,
            "appearance": AppearanceChoice.system.rawValue,
            "fontName": "",
            "fontSize": 14.0,
            "chatWidth": 300.0,
            "ignoreWhitespace": false,
            "lineByLine": false,
            "wrapLines": true,
            "collapseUnchanged": false,
            "contextLines": 3,
            "showInvisibles": false,
            "wrapAround": true,
            "tabWidth": 4,
            "includeHiddenFiles": false,
            "largeFileLimitMB": 100,
            "expandChangedFolders": true,
            "preferTabs": false,
            "openPastedInFreeEditing": true,
            "agentConnectorEnabled": true,
            "syntaxColors": true,
            "language": LanguageChoice.system.rawValue,
            "diffPalette": DiffPalette.clear.id,
        ])
        minimapPosition = MinimapPosition(rawValue: d.string(forKey: "minimapPosition") ?? "") ?? .right
        abAssignment = ABAssignment(rawValue: d.string(forKey: "abAssignment") ?? "") ?? .olderLeft
        multiDrop = MultiDrop(rawValue: d.string(forKey: "multiDrop") ?? "") ?? .ignore
        multiDropPick = MultiDropPick(rawValue: d.string(forKey: "multiDropPick") ?? "") ?? .selection
        viewMode = ViewMode(rawValue: d.string(forKey: "viewMode") ?? "") ?? .blocks
        appearance = AppearanceChoice(rawValue: d.string(forKey: "appearance") ?? "") ?? .system
        fontName = d.string(forKey: "fontName") ?? ""
        fontSize = d.double(forKey: "fontSize")
        chatWidth = min(max(d.double(forKey: "chatWidth"), AgentChat.widthRange.lowerBound), AgentChat.widthRange.upperBound)
        ignoreWhitespace = d.bool(forKey: "ignoreWhitespace")
        lineByLine = d.bool(forKey: "lineByLine")
        wrapLines = d.bool(forKey: "wrapLines")
        collapseUnchanged = d.bool(forKey: "collapseUnchanged")
        contextLines = d.integer(forKey: "contextLines")
        showInvisibles = d.bool(forKey: "showInvisibles")
        wrapAround = d.bool(forKey: "wrapAround")
        tabWidth = d.integer(forKey: "tabWidth")
        includeHiddenFiles = d.bool(forKey: "includeHiddenFiles")
        largeFileLimitMB = d.integer(forKey: "largeFileLimitMB")
        expandChangedFolders = d.bool(forKey: "expandChangedFolders")
        preferTabs = d.bool(forKey: "preferTabs")
        openPastedInFreeEditing = d.bool(forKey: "openPastedInFreeEditing")
        noteName = d.string(forKey: "noteName") ?? ""
        agentConnectorEnabled = d.bool(forKey: "agentConnectorEnabled")
        syntaxColors = d.bool(forKey: "syntaxColors")
        diffPalette = d.string(forKey: "diffPalette") ?? DiffPalette.clear.id
        highlightIntensity = d.dictionary(forKey: "highlightIntensity") as? [String: Double] ?? [:]
        language = LanguageChoice(rawValue: d.string(forKey: "language") ?? "") ?? .system
        Localization.use(language.code)
        applyPalette()
    }

    var diffOptions: DiffOptions { DiffOptions(ignoreWhitespace: ignoreWhitespace, lineByLine: lineByLine) }
    var folderOptions: FolderOptions { FolderOptions(includeHidden: includeHiddenFiles, largeFileLimitMB: largeFileLimitMB) }

    var nsFont: NSFont {
        let size = CGFloat(max(8, min(72, fontSize)))
        if fontName == Prefs.monospacedFontTag { return NSFont.monospacedSystemFont(ofSize: size, weight: .regular) }
        if !fontName.isEmpty, let f = NSFontManager.shared.font(withFamily: fontName, traits: [], weight: 5, size: size) ?? NSFont(name: fontName, size: size) { return f }
        return NSFont.systemFont(ofSize: size)
    }

    var font: Font { Font(nsFont) }
    static let monospacedFontTag = "__monospaced__"

    func applyAppearance() {
        // Checks of the two themes force one with DIFFORM_APPEARANCE=dark or light.
        switch ProcessInfo.processInfo.environment["DIFFORM_APPEARANCE"] {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua); return
        case "light": NSApp.appearance = NSAppearance(named: .aqua); return
        default: break
        }
        switch appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    func biggerText() { fontSize = min(72, fontSize + 1) }
    func smallerText() { fontSize = max(8, fontSize - 1) }
}
