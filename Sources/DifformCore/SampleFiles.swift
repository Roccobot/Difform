import Foundation

/// The two sample files of the first launch and of the tour. They stay as they ship: each opening
/// copies them again from the app, and nothing saves over them (owner's 1.8.0 notes, B). Nothing
/// about them is kept either: no recents, no edit marks, no way to save them or their comparison
/// (owner's 1.10.0 notes, A).
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum SampleFiles {
    public static let names = ["Sample file 1.txt", "Sample file 2.txt"]

    /// Copies the originals of `source` into `folder`, over any copy that changed, and returns the
    /// two copies; nil when one of them is missing.
    @discardableResult
    public static func refresh(from source: URL, into folder: URL) -> (URL, URL)? {
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in names {
            let original = source.appendingPathComponent(name), copy = folder.appendingPathComponent(name)
            guard let wanted = try? Data(contentsOf: original) else { continue }
            if (try? Data(contentsOf: copy)) != wanted { try? wanted.write(to: copy, options: .atomic) }
        }
        let urls = names.map { folder.appendingPathComponent($0) }
        return urls.allSatisfy({ fm.fileExists(atPath: $0.path) }) ? (urls[0], urls[1]) : nil
    }

    /// Whether `url` is one of the copies in `folder`.
    public static func isSample(_ url: URL?, in folder: URL) -> Bool {
        guard let url else { return false }
        let dir = url.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().path
        return dir == folder.standardizedFileURL.resolvingSymlinksInPath().path && names.contains(url.lastPathComponent)
    }

    /// Whether either side of a pair is one of the copies in `folder`: such a pair is never listed
    /// in the recents, and its comparison (references, package, notes) is never saved.
    public static func involves(_ left: URL?, _ right: URL?, in folder: URL) -> Bool {
        isSample(left, in: folder) || isSample(right, in: folder)
    }
}
