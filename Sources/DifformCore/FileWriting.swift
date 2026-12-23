import Foundation

/// Writes over a file as a document app does. `Data.write` with `.atomic` puts a new file in the
/// place of the old one, and with the old one go its Finder tags, its creation date and every other
/// extended attribute; `replaceItemAt` carries them over, and still changes the file in one step.
public enum FileWriting {
    public static func write(_ data: Data, to url: URL) throws {
        let fm = FileManager.default
        // The file a symbolic link leads to: replacing the link itself would turn it into a file.
        let target = url.resolvingSymlinksInPath()
        // The replacement folder macOS gives for this volume, which the sandbox allows too.
        guard fm.fileExists(atPath: target.path),
              let staging = try? fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: target, create: true) else {
            return try data.write(to: target, options: .atomic)
        }
        defer { try? fm.removeItem(at: staging) }
        let copy = staging.appendingPathComponent(target.lastPathComponent)
        do {
            try data.write(to: copy)
            _ = try fm.replaceItemAt(target, withItemAt: copy)
        } catch {
            // A volume that can't exchange files: the text comes before the tags.
            try data.write(to: target, options: .atomic)
        }
    }
}
