import Foundation

/// Texts pasted on A or B of the start screen (the owner's 1.13.0 request, 'testo al volo'). A
/// pasted text lives in memory, and a backup of it is kept on disk while it is in use, in the
/// app's own folder (`Pasted`, one per instance), so a crash doesn't lose it; unless it is saved,
/// the backup goes to the Trash when the comparison closes. Here: the names of the backups, the
/// files left behind by a crash, the side a plain ⌘V fills, the preview of a text and the paths
/// that are in the Trash.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum PastedTexts {
    /// The folder of the backups, inside the instance's Application Support folder.
    public static let folderName = "Pasted"
    /// Where a backup goes when the Trash can't take it: emptied of what is older than
    /// `retentionDays`.
    public static let fallbackFolderName = "Temp"
    /// How long a backup left behind (or one in the fallback folder) is kept.
    public static let retentionDays = 7

    // MARK: Names

    /// The name of a new backup: `TempA_YYYYMMDDHHmm.txt` (or B), in the person's time zone, with
    /// `_2`, `_3`... when a backup of the same side and minute is already there (the owner's
    /// choice: concise names, an English prefix, the date in US order, no seconds).
    public static func fileName(left: Bool, date: Date, timeZone: TimeZone = .current, taken: (String) -> Bool) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let stamp = String(format: "%04d%02d%02d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
        let base = "Temp\(left ? "A" : "B")_\(stamp)"
        var name = base + ".txt"
        var n = 2
        while taken(name) {
            name = "\(base)_\(n).txt"
            n += 1
        }
        return name
    }

    /// A new backup's place in `folder`, never one already there.
    public static func newBackupURL(in folder: URL, left: Bool, date: Date = Date(), timeZone: TimeZone = .current) -> URL {
        let fm = FileManager.default
        let name = fileName(left: left, date: date, timeZone: timeZone) { fm.fileExists(atPath: folder.appendingPathComponent($0).path) }
        return folder.appendingPathComponent(name)
    }

    /// Whether a file name is one a backup gets.
    public static func isBackupName(_ name: String) -> Bool {
        name.range(of: #"^Temp[AB]_[0-9]{12}(_[0-9]+)?\.txt$"#, options: .regularExpression) != nil
    }

    /// Writes a backup (UTF-8), making its folder when needed.
    public static func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    // MARK: Files left behind

    /// The backups in `folder` that no open comparison uses (`inUse`, by path): left by a crash,
    /// or by a copy of Difform that was forced to quit. Newest first.
    public static func orphans(in folder: URL, inUse: Set<String>) -> [URL] {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { return [] }
        let used = Set(inUse.map { URL(fileURLWithPath: $0).standardizedFileURL.path })
        return names.filter(isBackupName)
            .map { folder.appendingPathComponent($0) }
            .filter { !used.contains($0.standardizedFileURL.path) }
            .sorted { modified($0) > modified($1) }
    }

    /// The files of `urls` last changed more than `days` days before `now`.
    public static func expired(_ urls: [URL], now: Date = Date(), days: Int = retentionDays) -> [URL] {
        let limit = now.addingTimeInterval(-Double(days) * 24 * 3600)
        return urls.filter { modified($0) < limit }
    }

    /// Everything in a folder (the fallback folder), for `expired`.
    public static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    }

    static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    // MARK: Which side

    public enum Slot: Equatable, Sendable { case left, right }

    /// The side a plain ⌘V fills (the owner's rules): the empty one when the other is filled,
    /// otherwise the one under the pointer, or A when the pointer is outside the window. An
    /// explicitly selected side takes priority while the start screen is open.
    public static func target(leftFilled: Bool, rightFilled: Bool, hovered: Slot?, selected: Slot? = nil) -> Slot? {
        if let selected, !(leftFilled && rightFilled) { return selected }
        switch (leftFilled, rightFilled) {
        case (true, true): return nil
        case (true, false): return .right
        case (false, true): return .left
        case (false, false): return hovered ?? .left
        }
    }

    /// The text of the clipboard, when there is one worth comparing: nil when it is missing, empty
    /// or only spaces and line breaks.
    public static func usableText(_ text: String?) -> String? {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }

    // MARK: Preview

    /// The start of a text for the small sheet of the start screen, with its counts.
    public struct Preview: Equatable, Sendable {
        public var lines: [String]
        public var lineCount: Int
        public var characterCount: Int
        public init(lines: [String], lineCount: Int, characterCount: Int) {
            self.lines = lines; self.lineCount = lineCount; self.characterCount = characterCount
        }
    }

    /// The first `lines` lines (tabs as spaces, each cut at `width` characters), the number of
    /// lines (a final line break doesn't make one more) and of characters.
    public static func preview(of text: String, lines: Int = 7, width: Int = 48) -> Preview {
        let split = TextDocument.splitLines(text)
        return preview(lines: split.lines, characterCount: text.count, first: lines, width: width)
    }

    /// The same for the lines of a document already read.
    public static func preview(of document: TextDocument, lines: Int = 7, width: Int = 48) -> Preview {
        let characters = document.lines.reduce(0) { $0 + $1.count } + max(0, document.lines.count - 1) + (document.endsWithNewline ? 1 : 0)
        return preview(lines: document.lines, characterCount: characters, first: lines, width: width)
    }

    static func preview(lines all: [String], characterCount: Int, first: Int, width: Int) -> Preview {
        let shown = all.prefix(first).map { line -> String in
            let flat = line.replacingOccurrences(of: "\t", with: "    ")
            return flat.count > width ? String(flat.prefix(width)) : flat
        }
        return Preview(lines: shown, lineCount: all.count, characterCount: characterCount)
    }

    // MARK: The Trash

    /// Whether a path is in the Trash (the person's, or a volume's): such files are never offered
    /// as recent comparisons.
    public static func isInTrash(_ path: String) -> Bool {
        let parts = URL(fileURLWithPath: path).standardizedFileURL.pathComponents
        return parts.contains(".Trash") || parts.contains(".Trashes")
    }
}
