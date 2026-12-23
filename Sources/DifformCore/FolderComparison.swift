import Foundation

public enum ItemStatus: String, Codable, Sendable {
    case equal, different, onlyLeft, onlyRight, kindMismatch, error
}

public struct FileInfo: Sendable, Codable, Equatable {
    public var size: Int64
    public var modified: Date?
    public var isDirectory: Bool
    public var isSymlink: Bool
}

public final class FolderItem: Identifiable, @unchecked Sendable {
    public let id: String          // relative path
    public let left: FileInfo?
    public let right: FileInfo?
    public internal(set) var status: ItemStatus
    public internal(set) var children: [FolderItem]
    /// Equal only because of the large-file rule (same size, contents not read).
    public internal(set) var assumedEqualBySize = false
    public internal(set) var errorMessage: String?

    /// The last part of the relative path (not stored: on huge trees every string counts).
    public var name: String {
        guard let slash = id.lastIndex(of: "/") else { return id }
        return String(id[id.index(after: slash)...])
    }

    public var isDirectory: Bool { (left?.isDirectory ?? false) || (right?.isDirectory ?? false) }

    init(id: String, left: FileInfo?, right: FileInfo?, status: ItemStatus, children: [FolderItem] = []) {
        self.id = id
        self.left = left
        self.right = right
        self.status = status
        self.children = children
    }
}

public struct FolderOptions: Sendable, Equatable {
    public var includeHidden: Bool
    /// Files at least this big with equal sizes are assumed equal (0 = always read).
    public var largeFileLimitBytes: Int64
    public var ignoredNames: Set<String>

    public init(includeHidden: Bool = false, largeFileLimitMB: Int = 100, ignoredNames: Set<String> = [".DS_Store"]) {
        self.includeHidden = includeHidden
        self.largeFileLimitBytes = Int64(largeFileLimitMB) * 1_048_576
        self.ignoredNames = ignoredNames
    }
}

public struct FolderSummary: Sendable, Codable {
    public var different = 0
    public var equal = 0
    public var unmatched = 0
    public var ignored = 0
    public var errors = 0
}

/// How far a folder comparison has got: items listed, then files whose contents are compared.
public struct FolderProgress: Sendable, Equatable {
    public var listed = 0
    public var compared = 0
    public var toCompare = 0
    public init() {}
}

/// A flag another thread sets to stop a comparison.
public final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    public init() {}
    public var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return value }
    public func cancel() { lock.lock(); value = true; lock.unlock() }
}

/// Compares two folder trees in two passes: first the names and metadata of every item (cheap,
/// one directory at a time, its temporary objects freed as it goes), then the contents of the
/// files whose sizes match, read in parallel on every core. Both passes stop when cancelled.
public final class FolderComparison: @unchecked Sendable {
    public let leftURL: URL
    public let rightURL: URL
    public let options: FolderOptions
    public private(set) var root: FolderItem
    public private(set) var summary = FolderSummary()
    public private(set) var wasCancelled = false

    private let cancel: CancelFlag
    private let report: ((FolderProgress) -> Void)?
    private var progress = FolderProgress()
    private var lastReport = Date.distantPast
    private let progressLock = NSLock()
    /// Same-size file pairs whose contents still have to be read.
    private var pending: [(item: FolderItem, left: String, right: String)] = []

    public init(left: URL, right: URL, options: FolderOptions = FolderOptions(), cancel: CancelFlag = CancelFlag(),
                progress: ((FolderProgress) -> Void)? = nil) {
        self.leftURL = left
        self.rightURL = right
        self.options = options
        self.cancel = cancel
        self.report = progress
        self.root = FolderItem(id: "", left: nil, right: nil, status: .equal)
        let top = FolderItem(id: "", left: Self.info(left), right: Self.info(right), status: .equal)
        top.children = compareDirectory(relative: "", into: top)
        compareContents()
        wasCancelled = cancel.isCancelled
        settle(top.children)
        if top.status == .error {
            summary.errors += 1
        } else {
            top.status = top.children.allSatisfy { $0.status == .equal } ? .equal : .different
        }
        root = top
        pending = []
    }

    static let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .isSymbolicLinkKey]

    static func info(_ url: URL) -> FileInfo? {
        guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
        return FileInfo(size: Int64(v.fileSize ?? 0), modified: v.contentModificationDate, isDirectory: v.isDirectory ?? false, isSymlink: v.isSymbolicLink ?? false)
    }

    /// Reports progress at most ten times a second.
    private func tick(_ change: (inout FolderProgress) -> Void) {
        progressLock.lock()
        change(&progress)
        let now = Date()
        let due = now.timeIntervalSince(lastReport) > 0.1
        if due { lastReport = now }
        let snapshot = progress
        progressLock.unlock()
        if due { report?(snapshot) }
    }

    /// One directory's entries with their metadata, read in one go. A directory that can't be
    /// listed is an error, never an empty directory (the 1.8.0 review: an unreadable folder
    /// compared with an empty one came out equal, with no errors).
    private func list(_ url: URL) -> Result<[String: FileInfo], Error> {
        autoreleasepool {
            let items: [URL]
            do { items = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Self.keys, options: []) } catch { return .failure(error) }
            var out: [String: FileInfo] = [:]
            out.reserveCapacity(items.count)
            for item in items {
                let name = item.lastPathComponent
                if options.ignoredNames.contains(name) || (!options.includeHidden && name.hasPrefix(".")) {
                    summary.ignored += 1
                    continue
                }
                if let info = Self.info(item) { out[name] = info }
            }
            return .success(out)
        }
    }

    /// The entries of a directory, or nothing with the directory's item marked as an error.
    private func entries(_ url: URL, of item: FolderItem) -> [String: FileInfo]? {
        switch list(url) {
        case .success(let entries): return entries
        case .failure(let error):
            item.status = .error
            item.errorMessage = error.localizedDescription
            return nil
        }
    }

    private static func sorted(_ names: some Sequence<String>) -> [String] {
        names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func compareDirectory(relative: String, into parent: FolderItem) -> [FolderItem] {
        if cancel.isCancelled { return [] }
        // A folder opened through a symbolic link: the system lists the real one, not the link.
        guard let l = entries(relative.isEmpty ? leftURL.resolvingSymlinksInPath() : leftURL.appendingPathComponent(relative), of: parent),
              let r = entries(relative.isEmpty ? rightURL.resolvingSymlinksInPath() : rightURL.appendingPathComponent(relative), of: parent) else { return [] }
        var items: [FolderItem] = []
        items.reserveCapacity(max(l.count, r.count))
        for name in Self.sorted(Set(l.keys).union(r.keys)) {
            if cancel.isCancelled { break }
            tick { $0.listed += 1 }
            let rel = relative.isEmpty ? name : relative + "/" + name
            switch (l[name], r[name]) {
            case (let a?, nil):
                let item = FolderItem(id: rel, left: a, right: nil, status: .onlyLeft)
                if a.isDirectory { item.children = oneSided(rel: rel, left: true, item: item) }
                summary.unmatched += 1
                items.append(item)
            case (nil, let b?):
                let item = FolderItem(id: rel, left: nil, right: b, status: .onlyRight)
                if b.isDirectory { item.children = oneSided(rel: rel, left: false, item: item) }
                summary.unmatched += 1
                items.append(item)
            case (let a?, let b?):
                if a.isDirectory != b.isDirectory {
                    items.append(FolderItem(id: rel, left: a, right: b, status: .kindMismatch))
                } else if a.isDirectory {
                    let item = FolderItem(id: rel, left: a, right: b, status: .equal)
                    item.children = compareDirectory(relative: rel, into: item)
                    items.append(item)
                } else {
                    let item = FolderItem(id: rel, left: a, right: b, status: .equal)
                    classify(rel, a, b, item)
                    items.append(item)
                }
            case (nil, nil):
                continue
            }
        }
        return items
    }

    /// The contents of a folder on one side only. One that can't be listed keeps its status (it
    /// is still only on that side) and says why its contents are missing, counted as an error.
    private func oneSided(rel: String, left: Bool, item parent: FolderItem) -> [FolderItem] {
        if cancel.isCancelled { return [] }
        let entries: [String: FileInfo]
        switch list((left ? leftURL : rightURL).appendingPathComponent(rel)) {
        case .success(let found): entries = found
        case .failure(let error):
            parent.errorMessage = error.localizedDescription
            summary.errors += 1
            return []
        }
        return Self.sorted(entries.keys).map { name in
            tick { $0.listed += 1 }
            let info = entries[name]!
            let r = rel + "/" + name
            let item = FolderItem(id: r, left: left ? info : nil, right: left ? nil : info, status: left ? .onlyLeft : .onlyRight)
            if info.isDirectory { item.children = oneSided(rel: r, left: left, item: item) }
            return item
        }
    }

    /// Decides what can be decided from metadata; the rest waits for the contents pass.
    private func classify(_ rel: String, _ a: FileInfo, _ b: FileInfo, _ item: FolderItem) {
        let lp = leftURL.appendingPathComponent(rel).path, rp = rightURL.appendingPathComponent(rel).path
        if a.isSymlink || b.isSymlink {
            let la = try? FileManager.default.destinationOfSymbolicLink(atPath: lp)
            let lb = try? FileManager.default.destinationOfSymbolicLink(atPath: rp)
            item.status = la == lb ? .equal : .different
        } else if a.size != b.size {
            item.status = .different
        } else if options.largeFileLimitBytes > 0 && a.size >= options.largeFileLimitBytes {
            item.assumedEqualBySize = true
        } else if a.size > 0 {
            pending.append((item, lp, rp))
        }
    }

    /// Reads the waiting file pairs in parallel, a batch per core.
    private func compareContents() {
        guard !pending.isEmpty, !cancel.isCancelled else { return }
        tick { $0.toCompare = pending.count }
        let work = pending
        let batches = max(1, min(work.count, ProcessInfo.processInfo.activeProcessorCount * 4))
        DispatchQueue.concurrentPerform(iterations: batches) { batch in
            var i = batch
            while i < work.count {
                if cancel.isCancelled { return }
                let entry = work[i]
                autoreleasepool {
                    do {
                        entry.item.status = try Self.sameContents(path: entry.left, entry.right) ? .equal : .different
                    } catch {
                        entry.item.status = .error
                        entry.item.errorMessage = error.localizedDescription
                    }
                }
                tick { $0.compared += 1 }
                i += batches
            }
        }
    }

    /// Folder statuses from their contents, and the counts of the summary.
    private func settle(_ items: [FolderItem]) {
        for item in items {
            switch item.status {
            case .onlyLeft, .onlyRight: continue
            case .kindMismatch: summary.different += 1
            case .error: summary.errors += 1
            default:
                if item.isDirectory {
                    settle(item.children)
                    item.status = item.children.allSatisfy { $0.status == .equal } ? .equal : .different
                } else if item.status == .equal {
                    summary.equal += 1
                } else {
                    summary.different += 1
                }
            }
        }
    }

    public static func sameContents(_ a: URL, _ b: URL) throws -> Bool {
        try sameContents(path: a.path, b.path)
    }

    /// Byte-by-byte comparison in 256 KiB chunks, into two buffers reused for the whole file.
    static func sameContents(path a: String, _ b: String) throws -> Bool {
        let fa = open(a, O_RDONLY), fb = open(b, O_RDONLY)
        defer { if fa >= 0 { close(fa) }; if fb >= 0 { close(fb) } }
        guard fa >= 0 else { throw CocoaError(.fileReadNoPermission, userInfo: [NSFilePathErrorKey: a]) }
        guard fb >= 0 else { throw CocoaError(.fileReadNoPermission, userInfo: [NSFilePathErrorKey: b]) }
        let size = 1 << 18
        let bufA = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
        let bufB = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
        defer { bufA.deallocate(); bufB.deallocate() }
        while true {
            let na = readFully(fa, bufA, size), nb = readFully(fb, bufB, size)
            if na < 0 || nb < 0 { throw CocoaError(.fileReadUnknown, userInfo: [NSFilePathErrorKey: na < 0 ? a : b]) }
            if na != nb || memcmp(bufA, bufB, na) != 0 { return false }
            if na == 0 { return true }
        }
    }

    private static func readFully(_ fd: Int32, _ buffer: UnsafeMutableRawPointer, _ count: Int) -> Int {
        var total = 0
        while total < count {
            let n = read(fd, buffer + total, count - total)
            if n < 0 { if errno == EINTR { continue }; return -1 }
            if n == 0 { break }
            total += n
        }
        return total
    }

    public var summaryDescription: String {
        var parts: [String] = []
        parts.append("\(summary.different) different")
        parts.append("\(summary.equal) equal")
        parts.append("\(summary.unmatched) unmatched")
        if summary.ignored > 0 { parts.append("\(summary.ignored) ignored") }
        if summary.errors > 0 { parts.append(summary.errors == 1 ? "1 error" : "\(summary.errors) errors") }
        return parts.joined(separator: ", ")
    }

    /// Every item in depth-first order, with its depth.
    public func flattened(filter: (FolderItem) -> Bool = { _ in true }) -> [(FolderItem, Int)] {
        var out: [(FolderItem, Int)] = []
        func walk(_ items: [FolderItem], _ depth: Int) {
            for item in items where filter(item) {
                out.append((item, depth))
                walk(item.children, depth + 1)
            }
        }
        walk(root.children, 0)
        return out
    }
}
