import Foundation
import Testing
@testable import DifformCore

/// Bivio-05: a note lives only in a saved comparison, and comes back when it is opened.
@Suite("Saved notes")
struct SavedNoteTests {
    private func folder() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("difform-notes-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private let note = SavedNote(author: "Rocco", person: true, side: "right", line: 3, change: nil,
                                 text: "Refuso da correggere.", marks: [[1, 3, 2, 10], [0, 3, 12, 15]])

    @Test func onlyWellFormedMarksCount() {
        let n = SavedNote(author: "R", person: true, side: "left", line: 1, change: nil, text: "",
                          marks: [[1, 3, 2, 10], [0, 3, 5, 3], [1, 2], [2, 1, 0, 4], [0, 0, 1, 2]])
        #expect(n.markList == [NoteMark(side: "right", line: 3, range: 2..<10)])
    }

    @Test func anEditThatMovesTheDifferenceKeepsTheNotesSaved() {
        let saved = SavedNote(author: "R", person: true, side: "left", line: 16, change: 4, text: "Aò")
        var moved = saved
        moved.change = 6
        #expect(SavedNote.same([saved], [moved]))
        // A note on a difference alone is placed by that number, so a new one is a change.
        let onDifference = SavedNote(author: "Agente", person: false, side: nil, line: nil, change: 4, text: "Qui")
        var other = onDifference
        other.change = 6
        #expect(!SavedNote.same([onDifference], [other]))
        var edited = saved
        edited.text = "Aò!"
        #expect(!SavedNote.same([saved], [edited]))
        #expect(!SavedNote.same([saved], []))
    }

    @Test func aReferenceKeepsItsNotes() throws {
        let dir = folder()
        let a = dir.appendingPathComponent("a.txt"), b = dir.appendingPathComponent("b.txt")
        try "uno".write(to: a, atomically: true, encoding: .utf8)
        try "due".write(to: b, atomically: true, encoding: .utf8)
        let saved = dir.appendingPathComponent("c.dre")
        try ReferenceComparison.write(left: a, right: b, notes: [note], to: saved)
        #expect(ReferenceComparison.notes(saved) == [note])
        try ReferenceComparison.write(left: a, right: b, to: saved)
        #expect(ReferenceComparison.notes(saved).isEmpty)
    }

    @Test func aPackageKeepsItsNotes() throws {
        let dir = folder()
        let a = dir.appendingPathComponent("a.txt"), b = dir.appendingPathComponent("b.txt")
        try "uno".write(to: a, atomically: true, encoding: .utf8)
        try "due".write(to: b, atomically: true, encoding: .utf8)
        let package = dir.appendingPathComponent("c.difform")
        try PackageComparison.create(at: package, left: a, right: b)
        #expect(PackageComparison.notes(package).isEmpty)
        try PackageComparison.writeNotes([note], to: package)
        #expect(PackageComparison.notes(package) == [note])
        try PackageComparison.writeNotes([], to: package)
        #expect(PackageComparison.notes(package).isEmpty)
    }
}
