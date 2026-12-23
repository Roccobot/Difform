import Foundation

/// The two texts of a comparison while they are edited: always the newest ones, whatever the
/// window still shows. Comparing two long texts takes a moment and its result arrives later, so
/// saving, swapping and every further edit start from here, and none works on the texts of before.
/// It also keeps each side as it is in its file, which tells at any time whether there is
/// something to save: after an edit, a save, an undo of either, in any order.
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct EditedTexts: Sendable {
    public private(set) var left: TextDocument
    public private(set) var right: TextDocument
    private var savedLeft: TextDocument
    private var savedRight: TextDocument
    /// The side differs from its file.
    public private(set) var leftDirty = false
    public private(set) var rightDirty = false

    /// Two texts just read: they are what the files hold.
    public init(left: TextDocument, right: TextDocument) {
        self.left = left
        self.right = right
        savedLeft = left
        savedRight = right
    }

    /// The texts after an edit, or as they were before it.
    public mutating func set(left: TextDocument, right: TextDocument) {
        self.left = left
        self.right = right
        leftDirty = !left.sameContent(as: savedLeft)
        rightDirty = !right.sameContent(as: savedRight)
    }

    /// The left text is in its file now.
    public mutating func markLeftSaved() { savedLeft = left; leftDirty = false }
    public mutating func markRightSaved() { savedRight = right; rightDirty = false }

    /// Another file takes a side; the other one keeps its text and its edits.
    public mutating func loadLeft(_ document: TextDocument) { left = document; markLeftSaved() }
    public mutating func loadRight(_ document: TextDocument) { right = document; markRightSaved() }

    /// A becomes B: each text goes with its file and its edits.
    public mutating func swap() {
        (left, right) = (right, left)
        (savedLeft, savedRight) = (savedRight, savedLeft)
        (leftDirty, rightDirty) = (rightDirty, leftDirty)
    }

    /// Back to what the files held when they were last read or written.
    public mutating func revert() { set(left: savedLeft, right: savedRight) }

    /// What is typed in the whole-file editors, as the texts it makes. A side typed back to what
    /// it was is left as it is, so opening and closing the editors never counts as an edit.
    public func applying(draftLeft: String, draftRight: String) -> (left: TextDocument, right: TextDocument) {
        (left.replacingText(draftLeft), right.replacingText(draftRight))
    }

    /// Where a line (0-based) of a text is after an edit elsewhere in it, or nil when the edit
    /// touched it: a click made on the rows of before finds its line again.
    public static func line(_ line: Int, from old: [String], to new: [String]) -> Int? {
        let shorter = min(old.count, new.count)
        var top = 0
        while top < shorter, old[top] == new[top] { top += 1 }
        if line < top { return line }
        var bottom = 0
        while bottom < shorter - top, old[old.count - 1 - bottom] == new[new.count - 1 - bottom] { bottom += 1 }
        return line >= old.count - bottom ? line + new.count - old.count : nil
    }

    /// The difference of `now` that was the one at `index` in `before`, a moment and an edit ago:
    /// the same lines on both sides, wherever they are now.
    public static func difference(_ index: Int, of before: TextComparison, in now: TextComparison) -> Int? {
        guard let old = before.span(ofDifference: index),
              let left = line(old.left.lowerBound, from: before.left.lines, to: now.left.lines),
              let right = line(old.right.lowerBound, from: before.right.lines, to: now.right.lines) else { return nil }
        return (0..<now.changeCount).first { now.span(ofDifference: $0).map { span in
            span.left == left..<(left + old.left.count) && span.right == right..<(right + old.right.count)
        } ?? false }
    }
}

extension UnsafeBufferPointer<UInt8> {
    func sameBytes(as other: Self) -> Bool {
        guard count == other.count else { return false }
        guard let a = baseAddress, let b = other.baseAddress, a != b else { return true }
        return memcmp(a, b, count) == 0
    }
}

extension String {
    /// Written with the same bytes: `==` takes an accent written in two ways for the same.
    public func sameBytes(as other: String) -> Bool {
        utf8.withContiguousStorageIfAvailable { a in
            other.utf8.withContiguousStorageIfAvailable { a.sameBytes(as: $0) } ?? a.elementsEqual(other.utf8)
        } ?? utf8.elementsEqual(other.utf8)
    }
}

extension TextDocument {
    /// The text as an editor shows it: its lines joined by line feeds, none at the end.
    public var editorText: String { lines.joined(separator: "\n") }

    /// Whether an editor's text is this document's, without building either again.
    public func isShown(by editorText: String) -> Bool {
        // Asked at every key of free editing: a text whose bytes are at hand is compared by lines.
        if let same = editorText.utf8.withContiguousStorageIfAvailable({ typed -> Bool in
            var at = 0
            for (i, line) in lines.enumerated() {
                if i > 0 {
                    guard at < typed.count, typed[at] == 0x0A else { return false }
                    at += 1
                }
                let count = line.utf8.count
                guard at + count <= typed.count else { return false }
                let rest = UnsafeBufferPointer(rebasing: typed[at..<at + count])
                guard line.utf8.withContiguousStorageIfAvailable({ $0.sameBytes(as: rest) }) ?? line.utf8.elementsEqual(rest) else { return false }
                at += count
            }
            return at == typed.count
        }) { return same }
        var typed = editorText.utf8.makeIterator()
        for (i, line) in lines.enumerated() {
            if i > 0, typed.next() != 0x0A { return false }
            for byte in line.utf8 where typed.next() != byte { return false }
        }
        return typed.next() == nil
    }

    func replacingText(_ editorText: String) -> TextDocument {
        if isShown(by: editorText) { return self }
        var out = self
        out.lines = FreeEditing.lines(editorText)
        return out
    }

    /// The same text, written the same way: a save of either gives the same file. The lines are
    /// compared byte by byte, as an accent written in two ways makes two files that differ.
    public func sameContent(as other: TextDocument) -> Bool {
        sameFormat(as: other) && Self.sameLines(lines, other.lines) && sameTerminators(as: other)
    }

    /// The same encoding, line endings and final newline.
    public func sameFormat(as other: TextDocument) -> Bool {
        encodingName == other.encodingName && lineEnding == other.lineEnding && endsWithNewline == other.endsWithNewline
    }

    /// With mixed line endings each line has its own: the same lines can still end differently.
    private func sameTerminators(as other: TextDocument) -> Bool {
        guard lineEnding == .mixed else { return true }
        if readTerminators == other.readTerminators, Self.sameLines(readLines, other.readLines) { return true }
        return text.utf8.elementsEqual(other.text.utf8)
    }

    /// Whether two runs of lines are the same byte by byte (`==` takes an accented letter and the
    /// letter with its accent apart for the same text).
    public static func sameLines<A: RandomAccessCollection, B: RandomAccessCollection>(_ a: A, _ b: B) -> Bool
    where A.Element == String, B.Element == String {
        a.count == b.count && zip(a, b).allSatisfy { $0.utf8.count == $1.utf8.count && $0.utf8.elementsEqual($1.utf8) }
    }
}

/// The text has a character its encoding can't write.
public struct TextEncodeError: Error, LocalizedError, Equatable, Sendable {
    public var title: String
    public var encoding: String
    /// The first line that has one (1-based), and the character.
    public var line: Int
    public var character: String

    public init(title: String, encoding: String, line: Int, character: String) {
        self.title = title; self.encoding = encoding; self.line = line; self.character = character
    }

    public var errorDescription: String? {
        "\(title) can't be saved as \(encoding): line \(line) has the character \(character), which that encoding doesn't have. Change the encoding to UTF-8 first."
    }
}

extension TextDocument {
    private var byteEncoding: String.Encoding? {
        switch encodingName {
        case "Windows Latin 1": return .windowsCP1252
        case "Mac OS Roman": return .macOSRoman
        default: return nil
        }
    }

    /// The file's bytes: the text in the encoding, line endings and final newline it was read
    /// with. An old encoding has few characters: one it lacks is an error, never a file that
    /// changes encoding on its own.
    public func encoded() throws -> Data {
        switch encodingName {
        case "UTF-8 (BOM)": return Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
        case "UTF-16": return text.data(using: .utf16) ?? Data(text.utf8)
        default: break
        }
        guard let encoding = byteEncoding else { return Data(text.utf8) }
        if let data = text.data(using: encoding) { return data }
        for (i, line) in lines.enumerated() where line.data(using: encoding) == nil {
            let character = line.first { String($0).data(using: encoding) == nil }
            throw TextEncodeError(title: title, encoding: encodingName, line: i + 1, character: character.map(String.init) ?? "")
        }
        throw TextEncodeError(title: title, encoding: encodingName, line: 1, character: "")
    }
}
