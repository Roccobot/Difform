import Foundation

/// A comparison saved as references to its two files (`.dre`): a small JSON text with each file's
/// path and a macOS bookmark, which finds the file again after it is moved or renamed. Neither
/// hard links (they break when an app saves by replacing the file, and can't cross disks) nor
/// symbolic links (they break on a move) would.
public enum ReferenceComparison {
    /// New saves use .dre (macOS keeps .dif for DV video, public.dv-movie, and .ref is too
    /// common); files saved as .ref, .difref or .dif before still open.
    public static let fileExtension = "dre"
    public static let readableExtensions = ["dre", "ref", "difref", "dif"]

    public enum Side: Equatable {
        case found(URL)
        /// The file can't be found: its name and where it was last.
        case missing(name: String, lastPath: String)
    }

    /// Security-scoped bookmarks (the App Store edition, in the sandbox, sets this).
    nonisolated(unsafe) public static var securityScoped = false
    static var creation: URL.BookmarkCreationOptions { securityScoped ? [.withSecurityScope] : [] }
    static var resolution: URL.BookmarkResolutionOptions { securityScoped ? [.withSecurityScope, .withoutUI, .withoutMounting] : [.withoutUI, .withoutMounting] }

    public static func write(left: URL, right: URL, notes: [SavedNote] = [], to url: URL) throws {
        func entry(_ file: URL) -> [String: Any] {
            var e: [String: Any] = ["path": file.path]
            if let bookmark = try? file.bookmarkData(options: creation, includingResourceValuesForKeys: nil, relativeTo: nil) {
                e["bookmark"] = bookmark.base64EncodedString()
            }
            return e
        }
        var object: [String: Any] = ["format": "difform-reference", "version": 1, "left": entry(left), "right": entry(right)]
        if !notes.isEmpty { object["notes"] = try SavedNote.encode(notes) }
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: url, options: .atomic)
    }

    public static func read(_ url: URL) throws -> (left: Side, right: Side) {
        let data = try Data(contentsOf: url)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["format"] as? String == "difform-reference",
              let left = object["left"] as? [String: Any], let right = object["right"] as? [String: Any] else {
            throw SavedComparisonError.unreadable(url.lastPathComponent)
        }
        return (resolve(left), resolve(right))
    }

    /// The bookmark first (it follows moves and renames), then the path as written.
    static func resolve(_ entry: [String: Any]) -> Side {
        let path = entry["path"] as? String ?? ""
        let fm = FileManager.default
        if let encoded = entry["bookmark"] as? String, let bookmark = Data(base64Encoded: encoded) {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: bookmark, options: resolution, relativeTo: nil, bookmarkDataIsStale: &stale) {
                if securityScoped { _ = url.startAccessingSecurityScopedResource() }
                if fm.fileExists(atPath: url.path), !url.path.contains("/.Trash/") { return .found(url) }
            }
        }
        if !path.isEmpty, fm.fileExists(atPath: path) { return .found(URL(fileURLWithPath: path)) }
        return .missing(name: (path as NSString).lastPathComponent, lastPath: path)
    }

    /// Points one side at another file, keeping the other as it was.
    public static func replace(side isLeft: Bool, with file: URL, in url: URL) throws {
        let data = try Data(contentsOf: url)
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SavedComparisonError.unreadable(url.lastPathComponent)
        }
        var e: [String: Any] = ["path": file.path]
        if let bookmark = try? file.bookmarkData(options: creation, includingResourceValuesForKeys: nil, relativeTo: nil) {
            e["bookmark"] = bookmark.base64EncodedString()
        }
        object[isLeft ? "left" : "right"] = e
        try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: url, options: .atomic)
    }
}

/// A comparison saved as a package (`.difform`): a folder macOS shows as one file, holding a copy
/// of both files as they were when saved and a history of every save. Opened, it edits only its
/// own copies, never the originals; the copies can be exported anywhere.
///
///     Name.difform/
///       manifest.json       format, the two names, where the originals were, dates
///       A/<name>, B/<name>  the current copies
///       history/0001/A/<name>, history/0001/B/<name>, ...   one snapshot per change
///       history.json        what each snapshot was (date, action)
public enum PackageComparison {
    public static let fileExtension = "difform"

    public struct Contents: Equatable {
        public let left: URL
        public let right: URL
    }

    /// Saves a new package. `leftText` and `rightText`, when given, are what each copy holds in
    /// place of the file on disk (edits not saved yet, a second history step); `notes` go with it.
    ///
    /// The whole package is built and checked in a staging folder first, and only then takes the
    /// place of the one already at `package`, in one step: a copy that fails half way leaves the
    /// old package as it was (the 1.8.0 review: removing it first lost it when a copy failed).
    public static func create(at package: URL, left: URL, right: URL, leftText: Data? = nil, rightText: Data? = nil, notes: [SavedNote] = []) throws {
        let fm = FileManager.default
        // The replacement folder macOS gives for this volume, which the sandbox allows too.
        let stagingRoot = (try? fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: package, create: true))
            ?? fm.temporaryDirectory.appendingPathComponent("difform-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: stagingRoot) }
        let staging = stagingRoot.appendingPathComponent(package.lastPathComponent)
        try fm.createDirectory(at: staging.appendingPathComponent("A"), withIntermediateDirectories: true)
        try fm.createDirectory(at: staging.appendingPathComponent("B"), withIntermediateDirectories: true)
        let copyA = staging.appendingPathComponent("A").appendingPathComponent(left.lastPathComponent)
        let copyB = staging.appendingPathComponent("B").appendingPathComponent(right.lastPathComponent)
        // Of a symbolic link, the file it leads to: a copy of the link would still be the original.
        try fm.copyItem(at: left.resolvingSymlinksInPath(), to: copyA)
        try fm.copyItem(at: right.resolvingSymlinksInPath(), to: copyB)
        let manifest: [String: Any] = [
            "format": "difform-package", "version": 1,
            "left": ["name": left.lastPathComponent, "original": left.path],
            "right": ["name": right.lastPathComponent, "original": right.path],
            "created": ISO8601DateFormatter().string(from: Date()),
        ]
        try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            .write(to: staging.appendingPathComponent("manifest.json"), options: .atomic)
        try recordHistory(staging, action: "saved")
        if leftText != nil || rightText != nil {
            if let leftText { try leftText.write(to: copyA, options: .atomic) }
            if let rightText { try rightText.write(to: copyB, options: .atomic) }
            try recordHistory(staging, action: "unsaved edits")
        }
        try writeNotes(notes, to: staging)
        _ = try open(staging)
        if fm.fileExists(atPath: package.path) {
            _ = try fm.replaceItemAt(package, withItemAt: staging)
        } else {
            try fm.moveItem(at: staging, to: package)
        }
    }

    public static func open(_ package: URL) throws -> Contents {
        let data = try Data(contentsOf: package.appendingPathComponent("manifest.json"))
        guard let manifest = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              manifest["format"] as? String == "difform-package",
              let left = (manifest["left"] as? [String: Any])?["name"] as? String,
              let right = (manifest["right"] as? [String: Any])?["name"] as? String else {
            throw SavedComparisonError.unreadable(package.lastPathComponent)
        }
        // The names come from a file someone else may have written: neither they nor a link may
        // lead out of the package, where an edit would change a file that isn't a copy.
        for name in [left, right] where name.isEmpty || name == "." || name == ".." || name.contains("/") {
            throw SavedComparisonError.unreadable(package.lastPathComponent)
        }
        let contents = Contents(left: package.appendingPathComponent("A").appendingPathComponent(left),
                                right: package.appendingPathComponent("B").appendingPathComponent(right))
        guard FileManager.default.fileExists(atPath: contents.left.path), FileManager.default.fileExists(atPath: contents.right.path) else {
            throw SavedComparisonError.unreadable(package.lastPathComponent)
        }
        let inside = package.resolvingSymlinksInPath().path + "/"
        guard contents.left.resolvingSymlinksInPath().path.hasPrefix(inside),
              contents.right.resolvingSymlinksInPath().path.hasPrefix(inside) else {
            throw SavedComparisonError.unreadable(package.lastPathComponent)
        }
        return contents
    }

    /// Whether a file lives inside a package (and so belongs to it).
    public static func package(containing file: URL) -> URL? {
        var url = file.deletingLastPathComponent()
        while url.path != "/" {
            if url.pathExtension == fileExtension { return url }
            url.deleteLastPathComponent()
        }
        return nil
    }

    /// Copies both current files into the next history snapshot and logs it.
    @discardableResult
    public static func recordHistory(_ package: URL, action: String) throws -> Int {
        let fm = FileManager.default
        let contents = try open(package)
        let historyDir = package.appendingPathComponent("history")
        try fm.createDirectory(at: historyDir, withIntermediateDirectories: true)
        let logURL = package.appendingPathComponent("history.json")
        var log = (try? JSONSerialization.jsonObject(with: Data(contentsOf: logURL)) as? [[String: Any]]) ?? []
        let number = log.count + 1
        let snapshot = historyDir.appendingPathComponent(String(format: "%04d", number))
        try fm.createDirectory(at: snapshot.appendingPathComponent("A"), withIntermediateDirectories: true)
        try fm.createDirectory(at: snapshot.appendingPathComponent("B"), withIntermediateDirectories: true)
        try fm.copyItem(at: contents.left, to: snapshot.appendingPathComponent("A").appendingPathComponent(contents.left.lastPathComponent))
        try fm.copyItem(at: contents.right, to: snapshot.appendingPathComponent("B").appendingPathComponent(contents.right.lastPathComponent))
        log.append(["snapshot": number, "date": ISO8601DateFormatter().string(from: Date()), "action": action])
        try JSONSerialization.data(withJSONObject: log, options: [.prettyPrinted, .withoutEscapingSlashes]).write(to: logURL, options: .atomic)
        return number
    }

    public static func history(_ package: URL) -> [[String: Any]] {
        (try? JSONSerialization.jsonObject(with: Data(contentsOf: package.appendingPathComponent("history.json"))) as? [[String: Any]]) ?? []
    }

    /// Copies the two current files into a folder; a name already there gets a number.
    @discardableResult
    public static func export(_ package: URL, to folder: URL) throws -> [URL] {
        let fm = FileManager.default
        let contents = try open(package)
        return try [contents.left, contents.right].map { file in
            var target = folder.appendingPathComponent(file.lastPathComponent)
            var n = 2
            while fm.fileExists(atPath: target.path) {
                let base = file.deletingPathExtension().lastPathComponent, ext = file.pathExtension
                target = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
                n += 1
            }
            try fm.copyItem(at: file, to: target)
            return target
        }
    }
}

public enum SavedComparisonError: Error, LocalizedError {
    case unreadable(String)
    public var errorDescription: String? {
        switch self {
        case .unreadable(let name): return "\(name) is not a Difform comparison, or it is damaged."
        }
    }
}

/// A saved comparison, a reference or a package: wherever it is dropped or opened it opens as a
/// comparison, never as a file or a folder to compare (Bivio-11).
public enum SavedComparisonFile {
    public static func isSaved(_ url: URL) -> Bool {
        url.isFileURL && (ReferenceComparison.readableExtensions + [PackageComparison.fileExtension]).contains(url.pathExtension.lowercased())
    }
}
