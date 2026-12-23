import Foundation
import Testing
@testable import DifformCore

/// The texts being edited: a save, a swap or an undo always starts from what was written last,
/// never from the comparison still on screen.
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Edited texts")
struct EditedTextsTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("difform-edited-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func texts(_ a: String, _ b: String) -> EditedTexts {
        EditedTexts(left: TextDocument(title: "A", text: a), right: TextDocument(title: "B", text: b))
    }

    /// Writes in the whole-file editor of A, saves at once and reads the file again.
    @Test func whatIsTypedIsWhatIsSaved() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("a.txt")
        try Data("one\r\ntwo\r\n".utf8).write(to: file)
        var t = EditedTexts(left: try TextLoader.load(url: file), right: TextDocument(title: "B", text: "one\ntwo\n"))
        #expect(!t.leftDirty && !t.rightDirty)
        let typed = t.applying(draftLeft: "one\ntwo, changed\nthree", draftRight: t.right.editorText)
        t.set(left: typed.left, right: typed.right)
        #expect(t.leftDirty && !t.rightDirty)
        try t.left.encoded().write(to: file)
        t.markLeftSaved()
        #expect(!t.leftDirty)
        #expect(try Data(contentsOf: file) == Data("one\r\ntwo, changed\r\nthree\r\n".utf8))
    }

    @Test func eachTextGoesWithItsFileWhenTheSidesAreSwapped() {
        var t = texts("a1\na2", "b1\nb2")
        let typed = t.applying(draftLeft: "a1\nedited", draftRight: "b1\nb2")
        t.set(left: typed.left, right: typed.right)
        t.swap()
        #expect(t.left.lines == ["b1", "b2"] && t.right.lines == ["a1", "edited"])
        #expect(!t.leftDirty && t.rightDirty)
        t.revert()
        #expect(t.left.lines == ["b1", "b2"] && t.right.lines == ["a1", "a2"])
        #expect(!t.leftDirty && !t.rightDirty)
    }

    /// Two edits in a row both count: the second starts from the first.
    @Test func editsInARowAddUp() {
        var t = texts("1\n2\n3", "x\n2\ny")
        var a = t.left
        a.lines[0] = "x"
        t.set(left: a, right: t.right)
        a = t.left
        a.lines[2] = "y"
        t.set(left: a, right: t.right)
        #expect(t.left.lines == ["x", "2", "y"])
    }

    /// Undoing an edit already saved leaves the text different from its file: there is something
    /// to save again. Undoing one never saved leaves nothing.
    @Test func undoAfterASaveIsSomethingToSave() {
        var t = texts("old", "b")
        let before = (t.left, t.right)
        var a = t.left
        a.lines = ["new"]
        t.set(left: a, right: t.right)
        t.markLeftSaved()
        t.set(left: before.0, right: before.1)
        #expect(t.leftDirty)
        t.set(left: a, right: t.right)
        #expect(!t.leftDirty)
    }

    @Test func anotherFileOnOneSideKeepsTheOtherSidesEdits() {
        var t = texts("a", "b")
        var b = t.right
        b.lines = ["b, edited"]
        t.set(left: t.left, right: b)
        t.loadLeft(TextDocument(title: "C", text: "c"))
        #expect(t.left.lines == ["c"] && !t.leftDirty)
        #expect(t.right.lines == ["b, edited"] && t.rightDirty)
    }

    /// Opening the editors and closing them is no edit, whatever the text ends with.
    @Test(arguments: ["", "\n", "one", "one\n", "one\n\n", "\none", "a\r\nb\r\n"])
    func anEditorLeftAloneChangesNothing(text: String) {
        var t = texts(text, text)
        #expect(t.left.isShown(by: t.left.editorText))
        let typed = t.applying(draftLeft: t.left.editorText, draftRight: t.right.editorText)
        t.set(left: typed.left, right: typed.right)
        #expect(!t.leftDirty && !t.rightDirty)
    }

    /// An accent written as one character or as two makes a different file, though it looks alike.
    @Test func anAccentWrittenAnotherWayIsAnEdit() {
        var t = texts("caff\u{E8}", "b")
        #expect(!t.left.isShown(by: "caffe\u{300}"))
        let typed = t.applying(draftLeft: "caffe\u{300}", draftRight: "b")
        t.set(left: typed.left, right: typed.right)
        #expect(t.leftDirty)
    }

    /// The quick way to compare (bytes at hand) and the slow one (AppKit's string) say the same.
    @Test(arguments: [("", true), ("caffè\n\n🌿 due", false), ("caffè\n🌿 due", true), ("caffè\n🌿 du", false),
                      ("caffè\n🌿 due\n", false), ("caffé\n🌿 due", false), ("caffè", false)])
    func theEditorTextIsComparedByBytes(typed: String, same: Bool) {
        let document = TextDocument(title: "A", text: typed.isEmpty ? "" : "caffè\n🌿 due")
        var native = typed
        native.makeContiguousUTF8()
        let bridged = NSMutableString(string: typed) as String
        #expect(document.isShown(by: native) == same)
        #expect(document.isShown(by: bridged) == same)
        #expect(native.sameBytes(as: document.editorText) == same)
        #expect(bridged.sameBytes(as: document.editorText) == same)
    }

    @Test func changingOnlyTheLineEndingsIsAnEdit() {
        var t = texts("a\nb\n", "b")
        var a = t.left
        a.lineEnding = .crlf
        t.set(left: a, right: t.right)
        #expect(t.leftDirty)
    }

    /// A text pasted with Windows or old Mac line endings: each one ends a line and none stays.
    @Test func pastedLineEndingsAreNotWrittenTwice() throws {
        #expect(FreeEditing.lines("a\r\nb\rc\nd") == ["a", "b", "c", "d"])
        #expect(FreeEditing.lines("") == [])
        #expect(FreeEditing.lines("a\n") == ["a", ""])
        let doc = TextDocument(title: "A", text: "x\r\ny\r\n")
        let typed = EditedTexts(left: doc, right: doc).applying(draftLeft: "x\r\nnew\r\ny", draftRight: "x\ny")
        #expect(try typed.left.encoded() == Data("x\r\nnew\r\ny\r\n".utf8))
    }

    @Test func aTextEmptiedLeavesAnEmptyFile() throws {
        let doc = TextDocument(title: "A", text: "one\n")
        let typed = EditedTexts(left: doc, right: doc).applying(draftLeft: "", draftRight: "one")
        #expect(try typed.left.encoded().isEmpty)
    }

    /// A character the file's encoding doesn't have stops the save and says where it is, instead
    /// of writing the whole file in another encoding.
    @Test func aCharacterTheEncodingLacksIsSaid() throws {
        var doc = try TextLoader.decode(data: Data([0x63, 0x61, 0x66, 0x66, 0xE8, 0x0A, 0x62]), title: "old.txt", path: nil)
        #expect(doc.encodingName == "Windows Latin 1")
        #expect(try doc.encoded() == Data([0x63, 0x61, 0x66, 0x66, 0xE8, 0x0A, 0x62]))
        doc.lines[1] = "b \u{2192} c"
        #expect(throws: TextEncodeError(title: "old.txt", encoding: "Windows Latin 1", line: 2, character: "\u{2192}")) { try doc.encoded() }
        doc.encodingName = "UTF-8"
        #expect(try doc.encoded() == Data("caff\u{E8}\nb \u{2192} c".utf8))
    }

    /// A click on the rows of before an edit finds its line again, above and below it, but not a
    /// line the edit touched.
    @Test func aLineIsFoundAgainAfterAnEditElsewhere() {
        let old = ["a", "b", "c", "d"], new = ["a", "x", "y", "z", "c", "d"]
        #expect(EditedTexts.line(0, from: old, to: new) == 0)
        #expect(EditedTexts.line(1, from: old, to: new) == nil)
        #expect(EditedTexts.line(2, from: old, to: new) == 4)
        #expect(EditedTexts.line(3, from: old, to: new) == 5)
        // The place after the last line, where a side with no lines there has its difference.
        #expect(EditedTexts.line(4, from: old, to: new) == 6)
        #expect(EditedTexts.line(1, from: old, to: old) == 1)
        #expect(EditedTexts.line(0, from: ["a"], to: []) == nil)
    }

    /// Two copies in a row: the second one, clicked while the first is still being compared, takes
    /// the difference that was clicked, which now has another number.
    @Test func aDifferenceIsFoundAgainAfterAnotherIsCopied() {
        let a = TextDocument(title: "A", text: "1\nkeep\n2\nkeep too\n3"), b = TextDocument(title: "B", text: "one\nmore\nkeep\ntwo\nkeep too\nthree")
        let before = TextComparison(left: a, right: b)
        #expect(before.changeCount == 3)
        var copied = a
        let first = before.span(ofDifference: 0)!
        copied.lines.replaceSubrange(first.left, with: b.lines[first.right])
        let now = TextComparison(left: copied, right: b)
        #expect(now.changeCount == 2)
        #expect(EditedTexts.difference(0, of: before, in: now) == nil)
        #expect(EditedTexts.difference(1, of: before, in: now) == 0)
        #expect(EditedTexts.difference(2, of: before, in: now) == 1)
        #expect(EditedTexts.difference(9, of: before, in: now) == nil)
    }

    /// A blank line opened and closed stays; one whose text is deleted goes.
    @Test func aBlockLeftAloneIsNoEdit() {
        #expect(FreeEditing.replacement(of: [""], with: "") == nil)
        #expect(FreeEditing.replacement(of: [], with: "") == nil)
        #expect(FreeEditing.replacement(of: ["a", "b"], with: "a\nb") == nil)
        #expect(FreeEditing.replacement(of: ["a"], with: "") == [])
        #expect(FreeEditing.replacement(of: ["a"], with: "a\r\nb") == ["a", "b"])
        #expect(FreeEditing.replacement(of: ["caff\u{E8}"], with: "caffe\u{300}") == ["caffe\u{300}"])
    }
}
