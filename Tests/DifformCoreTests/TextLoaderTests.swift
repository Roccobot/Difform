import Foundation
import Testing
@testable import DifformCore

/// A file that disappears from a comparison (deleted, moved, a disk unplugged): the load says it is
/// missing, by name, and the other side stays loaded on its own.
@Suite("Text loader")
struct TextLoaderTests {
    private func temporaryFile(_ text: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("difform-\(UUID().uuidString).txt")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test func aFileThatIsGoneIsMissing() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("difform-gone-\(UUID().uuidString).txt")
        #expect(throws: TextLoadError.missing(url.lastPathComponent)) { try TextLoader.load(url: url) }
    }

    @Test func theOtherSideStaysWhenOneIsMissing() throws {
        let present = try temporaryFile("one\ntwo\n")
        defer { try? FileManager.default.removeItem(at: present) }
        let gone = FileManager.default.temporaryDirectory.appendingPathComponent("difform-gone-\(UUID().uuidString).txt")
        let pair = TextPair(left: LoadedSide.load { try TextLoader.load(url: present) },
                            right: LoadedSide.load { try TextLoader.load(url: gone) })
        guard case .partial(let left, let right) = pair else { Issue.record("expected one side only"); return }
        #expect(left.document?.lines == ["one", "two"])
        #expect(right.error == .missing(gone.lastPathComponent))
    }

    @Test func twoReadableFilesAreCompared() throws {
        let a = try temporaryFile("a\n"), b = try temporaryFile("b\n")
        defer { try? FileManager.default.removeItem(at: a); try? FileManager.default.removeItem(at: b) }
        let pair = TextPair(left: LoadedSide.load { try TextLoader.load(url: a) },
                            right: LoadedSide.load { try TextLoader.load(url: b) })
        guard case .both = pair else { Issue.record("expected both sides"); return }
    }

    /// The 1.8.0 review: a text with mixed line endings came back all LF, even untouched lines.
    @Test func mixedLineEndingsStayAsTheyWere() {
        let read = "uno\r\ndue\ntre\rquattro\r\n"
        var doc = TextDocument(title: "misto", text: read)
        #expect(doc.lineEnding == .mixed)
        #expect(doc.text == read, "an untouched text is written back byte for byte")
        doc.lines.insert("nuova", at: 2)
        doc.lines[0] = "UNO"
        // The new and the changed line take the most common ending (CRLF); the others keep theirs.
        #expect(doc.text == "UNO\r\ndue\nnuova\r\ntre\rquattro\r\n")
        doc.lineEnding = .lf
        #expect(doc.text == "UNO\ndue\nnuova\ntre\nquattro\n", "choosing an ending makes them all the same")
    }
}
