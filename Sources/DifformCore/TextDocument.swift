import Foundation

/// A text loaded for comparison: its lines without line terminators, plus what was
/// learned while decoding it (encoding, line ending style, trailing newline).
public struct TextDocument: Sendable {
    public enum LineEnding: String, Sendable {
        case lf = "LF", crlf = "CRLF", cr = "CR", mixed = "Mixed", none = "None"
    }

    public var title: String
    public var path: String?
    public var lines: [String]
    public var encodingName: String
    public var lineEnding: LineEnding
    public var endsWithNewline: Bool
    public var byteCount: Int

    public init(title: String, path: String? = nil, text: String, encodingName: String = "UTF-8", byteCount: Int? = nil) {
        self.title = title
        self.path = path
        self.encodingName = encodingName
        self.byteCount = byteCount ?? text.utf8.count
        let split = TextDocument.splitLines(text)
        self.lines = split.lines
        self.lineEnding = split.ending
        self.endsWithNewline = split.endsWithNewline
    }

    /// Splits on LF, CRLF and CR. A final terminator does not create an extra empty line.
    static func splitLines(_ text: String) -> (lines: [String], ending: LineEnding, endsWithNewline: Bool) {
        var lines: [String] = []
        // Room for exactly as many lines as there are (a guess from the size reserved up to
        // twice as much on short lines, megabytes on big files).
        var breaks = 0
        _ = text.utf8.withContiguousStorageIfAvailable { bytes in
            for byte in bytes where byte == 0x0A || byte == 0x0D { breaks += 1 }
        }
        lines.reserveCapacity(breaks + 1)
        var lf = 0, crlf = 0, cr = 0
        let utf8 = text.utf8
        var start = utf8.startIndex
        var i = utf8.startIndex
        var endsWithNewline = false
        while i != utf8.endIndex {
            let byte = utf8[i]
            if byte == 0x0A || byte == 0x0D {
                lines.append(String(text[start..<i]))
                var next = utf8.index(after: i)
                if byte == 0x0D, next != utf8.endIndex, utf8[next] == 0x0A {
                    crlf += 1
                    next = utf8.index(after: next)
                } else if byte == 0x0D {
                    cr += 1
                } else {
                    lf += 1
                }
                i = next
                start = next
                endsWithNewline = (next == utf8.endIndex)
            } else {
                i = utf8.index(after: i)
            }
        }
        if start != utf8.endIndex {
            lines.append(String(text[start..<utf8.endIndex]))
            endsWithNewline = false
        }
        let kinds = [lf > 0, crlf > 0, cr > 0].filter { $0 }.count
        let ending: LineEnding
        if kinds > 1 { ending = .mixed }
        else if crlf > 0 { ending = .crlf }
        else if cr > 0 { ending = .cr }
        else if lf > 0 { ending = .lf }
        else { ending = .none }
        return (lines, ending, endsWithNewline)
    }

    public var text: String {
        let sep: String
        switch lineEnding {
        case .crlf: sep = "\r\n"
        case .cr: sep = "\r"
        default: sep = "\n"
        }
        return lines.joined(separator: sep) + (endsWithNewline ? sep : "")
    }
}

public enum TextLoadError: Error, LocalizedError, Equatable, Sendable {
    /// The file is not there any more: deleted, moved or on a disk no longer connected.
    case missing(String)
    case binary(String)
    /// None of the text encodings Difform knows reads it.
    case unknownEncoding(String)
    /// The file is there but can't be read (permissions, a read error); the system's reason.
    case unreadable(String, String)

    /// The file's name, which every case carries.
    public var fileName: String {
        switch self {
        case .missing(let name), .binary(let name), .unknownEncoding(let name), .unreadable(let name, _): return name
        }
    }

    public var errorDescription: String? {
        switch self {
        case .missing(let name): return "The file \(name) is no longer available."
        case .binary(let name): return "\(name) is not a text file."
        case .unknownEncoding(let name): return "\(name) uses a text encoding Difform doesn't know."
        case .unreadable(let name, let reason): return "\(name) can't be read: \(reason)"
        }
    }
}

/// One side of a text comparison as it was loaded: its text, or why it couldn't be.
public enum LoadedSide: Sendable {
    case document(TextDocument)
    case failed(TextLoadError)

    public var document: TextDocument? { if case .document(let d) = self { return d } else { return nil } }
    public var error: TextLoadError? { if case .failed(let e) = self { return e } else { return nil } }

    /// Loads a side, keeping a load error as the side's state.
    public static func load(_ read: () throws -> TextDocument) -> LoadedSide {
        do { return .document(try read()) }
        catch let error as TextLoadError { return .failed(error) }
        catch { return .failed(.unreadable("", error.localizedDescription)) }
    }
}

/// What a text comparison can show of two files: both texts, compared, or each side on its own
/// when one of them (or both) couldn't be loaded, so a file that is still there stays on screen.
public enum TextPair: Sendable {
    case both(TextDocument, TextDocument)
    case partial(left: LoadedSide, right: LoadedSide)

    public init(left: LoadedSide, right: LoadedSide) {
        if let a = left.document, let b = right.document { self = .both(a, b) }
        else { self = .partial(left: left, right: right) }
    }
}

public enum TextLoader {
    /// Whether a file or folder can be compared: folders always, files when their first 8 KB
    /// hold no zero byte (or start with a UTF-16 byte order mark), as `decode` decides.
    public static func isComparable(_ url: URL) -> Bool {
        var dir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &dir) else { return false }
        if dir.boolValue { return true }
        guard let handle = try? FileHandle(forReadingFrom: url) else { return true }
        defer { try? handle.close() }
        let probe = (try? handle.read(upToCount: 8192)) ?? Data()
        if probe.starts(with: [0xFF, 0xFE]) || probe.starts(with: [0xFE, 0xFF]) { return true }
        return !probe.contains(0)
    }

    /// Reads a file and decodes it as text. Binary files (a zero byte in the first 8 KB)
    /// are refused, so the comparison never shows garbage.
    public static func load(url: URL) throws -> TextDocument {
        let data: Data
        do {
            data = try Data(contentsOf: url, options: [.mappedIfSafe])
        } catch {
            if !FileManager.default.fileExists(atPath: url.path) { throw TextLoadError.missing(url.lastPathComponent) }
            throw TextLoadError.unreadable(url.lastPathComponent, error.localizedDescription)
        }
        return try decode(data: data, title: url.lastPathComponent, path: url.path)
    }

    public static func decode(data: Data, title: String, path: String?) throws -> TextDocument {
        if data.isEmpty {
            return TextDocument(title: title, path: path, text: "", byteCount: 0)
        }
        // Byte order marks first.
        if data.starts(with: [0xEF, 0xBB, 0xBF]), let s = String(data: data.dropFirst(3), encoding: .utf8) {
            return TextDocument(title: title, path: path, text: s, encodingName: "UTF-8 (BOM)", byteCount: data.count)
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let s = String(data: data, encoding: .utf16) {
            return TextDocument(title: title, path: path, text: s, encodingName: "UTF-16", byteCount: data.count)
        }
        let probe = data.prefix(8192)
        if probe.contains(0) {
            throw TextLoadError.binary(title)
        }
        if let s = String(data: data, encoding: .utf8) {
            return TextDocument(title: title, path: path, text: s, encodingName: "UTF-8", byteCount: data.count)
        }
        if let s = String(data: data, encoding: .windowsCP1252) {
            return TextDocument(title: title, path: path, text: s, encodingName: "Windows Latin 1", byteCount: data.count)
        }
        if let s = String(data: data, encoding: .macOSRoman) {
            return TextDocument(title: title, path: path, text: s, encodingName: "Mac OS Roman", byteCount: data.count)
        }
        throw TextLoadError.unknownEncoding(title)
    }
}
