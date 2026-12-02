import Foundation

/// A note under a comparison, as a saved comparison keeps it (Bivio-05: notes are working notes;
/// they live only in a .dre or .difform, never in the text files). `person` tells the person's
/// own notes from an agent's; `side` and `line` place it on a line of A or B, `change` on a
/// difference; `marks` are the words it is about, each as [side (0 A, 1 B), line (1-based), start,
/// end] in characters (a selection added later with Add to note is one more mark).
/// Author: Rocco Casadei, a.k.a. Roccobot
public struct SavedNote: Codable, Equatable, Sendable {
    public var author: String
    public var person: Bool
    public var side: String?
    public var line: Int?
    public var change: Int?
    public var text: String
    public var marks: [[Int]]

    public init(author: String, person: Bool, side: String?, line: Int?, change: Int?, text: String, marks: [[Int]] = []) {
        self.author = author; self.person = person; self.side = side; self.line = line
        self.change = change; self.text = text; self.marks = marks
    }

    /// Whether two lists hold the same notes. A note on a line is the same note when an edit
    /// moves the number of its difference (the owner's 1.7.0 screen test: an edit in a package
    /// left the notes counted as not saved).
    public static func same(_ a: [SavedNote], _ b: [SavedNote]) -> Bool {
        func comparable(_ list: [SavedNote]) -> [SavedNote] {
            list.map { note in
                var n = note
                if n.line != nil { n.change = nil }
                return n
            }
        }
        return comparable(a) == comparable(b)
    }

    /// The marks, the malformed ones left out.
    public var markList: [NoteMark] {
        marks.compactMap { m in
            guard m.count == 4, m[0] == 0 || m[0] == 1, m[1] > 0, m[2] >= 0, m[2] < m[3] else { return nil }
            return NoteMark(side: m[0] == 1 ? "right" : "left", line: m[1], range: m[2]..<m[3])
        }
    }
}

/// Words a note is about: on a side and line (1-based), in characters of that line.
public struct NoteMark: Equatable, Sendable {
    public var side: String
    public var line: Int
    public var range: Range<Int>
    public init(side: String, line: Int, range: Range<Int>) { self.side = side; self.line = line; self.range = range }
    public var saved: [Int] { [side == "right" ? 1 : 0, line, range.lowerBound, range.upperBound] }
}

extension SavedNote {
    static func encode(_ notes: [SavedNote]) throws -> Any {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(notes))
    }

    static func decode(_ object: Any?) -> [SavedNote] {
        guard let object, let data = try? JSONSerialization.data(withJSONObject: object) else { return [] }
        return (try? JSONDecoder().decode([SavedNote].self, from: data)) ?? []
    }
}

public extension ReferenceComparison {
    /// The notes saved in a .dre (none in one saved before 1.6.0).
    static func notes(_ url: URL) -> [SavedNote] {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        return SavedNote.decode(object["notes"])
    }
}

public extension PackageComparison {
    /// The notes of a .difform, in notes.json beside the manifest (none before 1.6.0).
    static func notes(_ package: URL) -> [SavedNote] {
        guard let data = try? Data(contentsOf: package.appendingPathComponent("notes.json")),
              let object = try? JSONSerialization.jsonObject(with: data) else { return [] }
        return SavedNote.decode(object)
    }

    static func writeNotes(_ notes: [SavedNote], to package: URL) throws {
        let file = package.appendingPathComponent("notes.json")
        if notes.isEmpty { try? FileManager.default.removeItem(at: file); return }
        try JSONSerialization.data(withJSONObject: SavedNote.encode(notes), options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            .write(to: file, options: .atomic)
    }
}
