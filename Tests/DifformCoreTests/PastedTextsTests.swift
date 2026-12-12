import Foundation
import Testing
@testable import DifformCore

/// Texts pasted on A or B (the owner's 1.13.0 request): the backups' names, the files left
/// behind, the side a plain ⌘V fills, the preview and the Trash.
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Pasted texts")
struct PastedTextsTests {
    private let rome = TimeZone(identifier: "Europe/Rome")!

    private func date(_ text: String) -> Date {
        let f = ISO8601DateFormatter()
        return f.date(from: text)!
    }

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PastedTexts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func namesHaveTheSideAndTheMinuteInRomeTime() {
        // 14:16 UTC is 15:16 in Rome in December.
        let when = date("2026-12-11T14:16:59Z")
        #expect(PastedTexts.fileName(left: true, date: when, timeZone: rome) { _ in false } == "TempA_202612111516.txt")
        #expect(PastedTexts.fileName(left: false, date: when, timeZone: rome) { _ in false } == "TempB_202612111516.txt")
    }

    @Test func aNameTakenInTheSameMinuteGetsANumber() {
        let when = date("2026-12-11T14:16:00Z")
        var taken: Set<String> = ["TempA_202612111516.txt"]
        let second = PastedTexts.fileName(left: true, date: when, timeZone: rome) { taken.contains($0) }
        #expect(second == "TempA_202612111516_2.txt")
        taken.insert(second)
        #expect(PastedTexts.fileName(left: true, date: when, timeZone: rome) { taken.contains($0) } == "TempA_202612111516_3.txt")
    }

    @Test func newBackupsNeverTakeAFileAlreadyThere() throws {
        let dir = try folder()
        let when = date("2026-12-11T14:16:00Z")
        let first = PastedTexts.newBackupURL(in: dir, left: true, date: when, timeZone: rome)
        try PastedTexts.write("one", to: first)
        let second = PastedTexts.newBackupURL(in: dir, left: true, date: when, timeZone: rome)
        #expect(first.lastPathComponent == "TempA_202612111516.txt")
        #expect(second.lastPathComponent == "TempA_202612111516_2.txt")
    }

    @Test func onlyBackupNamesAreRecognised() {
        #expect(PastedTexts.isBackupName("TempA_202612111516.txt"))
        #expect(PastedTexts.isBackupName("TempB_202612111516_12.txt"))
        #expect(!PastedTexts.isBackupName("TempC_202612111516.txt"))
        #expect(!PastedTexts.isBackupName("TempA_2026121115.txt"))
        #expect(!PastedTexts.isBackupName("notes.txt"))
        #expect(!PastedTexts.isBackupName("TempA_202612111516.txt.bak"))
    }

    @Test func writingMakesTheFolderAndKeepsTheText() throws {
        let dir = try folder().appendingPathComponent("Pasted")
        let url = dir.appendingPathComponent("TempA_202612111516.txt")
        try PastedTexts.write("città\nè così\n", to: url)
        #expect(try String(contentsOf: url, encoding: .utf8) == "città\nè così\n")
        try PastedTexts.write("updated", to: url)
        #expect(try String(contentsOf: url, encoding: .utf8) == "updated")
    }

    @Test func orphansAreTheBackupsNobodyUses() throws {
        let dir = try folder()
        let used = dir.appendingPathComponent("TempA_202612111516.txt")
        let left = dir.appendingPathComponent("TempB_202612111516.txt")
        try PastedTexts.write("a", to: used)
        try PastedTexts.write("b", to: left)
        try PastedTexts.write("c", to: dir.appendingPathComponent("unrelated.txt"))
        let orphans = PastedTexts.orphans(in: dir, inUse: [used.path])
        #expect(orphans.map(\.lastPathComponent) == ["TempB_202612111516.txt"])
        #expect(PastedTexts.orphans(in: dir.appendingPathComponent("missing"), inUse: []).isEmpty)
    }

    @Test func backupsExpireAfterTheRetention() throws {
        let dir = try folder()
        let old = dir.appendingPathComponent("TempA_202612011000.txt"), fresh = dir.appendingPathComponent("TempB_202612111000.txt")
        try PastedTexts.write("old", to: old)
        try PastedTexts.write("fresh", to: fresh)
        let now = Date()
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-8 * 24 * 3600)], ofItemAtPath: old.path)
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-6 * 24 * 3600)], ofItemAtPath: fresh.path)
        #expect(PastedTexts.expired([old, fresh], now: now).map(\.lastPathComponent) == ["TempA_202612011000.txt"])
        #expect(PastedTexts.expired(PastedTexts.contents(of: dir), now: now).count == 1)
    }

    @Test func aPlainPasteFillsTheEmptySideOrTheOneUnderThePointer() {
        #expect(PastedTexts.target(leftFilled: false, rightFilled: false, hovered: nil) == .left)
        #expect(PastedTexts.target(leftFilled: false, rightFilled: false, hovered: .left, selected: .right) == .right)
        #expect(PastedTexts.target(leftFilled: true, rightFilled: false, hovered: .right, selected: .left) == .left)
        #expect(PastedTexts.target(leftFilled: true, rightFilled: true, hovered: .left, selected: .left) == nil)
        #expect(PastedTexts.target(leftFilled: false, rightFilled: false, hovered: .right) == .right)
        #expect(PastedTexts.target(leftFilled: false, rightFilled: false, hovered: .left) == .left)
        // A side already filled sends the text to the other one, wherever the pointer is.
        #expect(PastedTexts.target(leftFilled: true, rightFilled: false, hovered: .left) == .right)
        #expect(PastedTexts.target(leftFilled: false, rightFilled: true, hovered: .right) == .left)
        #expect(PastedTexts.target(leftFilled: true, rightFilled: true, hovered: .left) == nil)
    }

    @Test func emptyOrBlankClipboardsHaveNoText() {
        #expect(PastedTexts.usableText(nil) == nil)
        #expect(PastedTexts.usableText("") == nil)
        #expect(PastedTexts.usableText("  \n\t\r\n ") == nil)
        #expect(PastedTexts.usableText("  x  ") == "  x  ")
    }

    @Test func thePreviewShowsTheFirstLinesAndTheCounts() {
        let text = (1...10).map { "line \($0)" }.joined(separator: "\n") + "\n"
        let p = PastedTexts.preview(of: text)
        #expect(p.lines == (1...7).map { "line \($0)" })
        #expect(p.lineCount == 10)
        #expect(p.characterCount == text.count)
    }

    @Test func thePreviewCutsLongLinesAndExpandsTabs() {
        let p = PastedTexts.preview(of: "\tx\r\n" + String(repeating: "é", count: 80), lines: 7, width: 10)
        #expect(p.lines == ["    x", String(repeating: "é", count: 10)])
        #expect(p.lineCount == 2)
    }

    @Test func aDocumentsPreviewCountsItsCharacters() {
        let doc = TextDocument(title: "a.txt", text: "ab\ncd\n")
        let p = PastedTexts.preview(of: doc)
        #expect(p.lines == ["ab", "cd"])
        #expect(p.lineCount == 2)
        #expect(p.characterCount == 6)
    }

    @Test func pathsInTheTrashAreRecognised() {
        #expect(PastedTexts.isInTrash("/Users/rocco/.Trash/notes.txt"))
        #expect(PastedTexts.isInTrash("/Volumes/Disk/.Trashes/501/notes.txt"))
        #expect(!PastedTexts.isInTrash("/Users/rocco/Documents/notes.txt"))
        #expect(!PastedTexts.isInTrash("/Users/rocco/Documents/.Trash-like/notes.txt"))
    }
}
