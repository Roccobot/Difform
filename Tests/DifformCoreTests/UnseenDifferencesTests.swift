import Foundation
import Testing
@testable import DifformCore

/// Two files that read the same and aren't: the comparison says so, the command too, and the diff
/// it prints works as a patch.
@Suite("Differences that don't show")
struct UnseenDifferencesTests {
    static func text(_ s: String, encoding: String = "UTF-8") -> TextDocument {
        TextDocument(title: "t", text: s, encodingName: encoding)
    }

    static func likeness(_ a: TextDocument, _ b: TextDocument, _ options: DiffOptions = DiffOptions()) -> TextComparison.Likeness? {
        TextComparison(left: a, right: b, options: options).likeness
    }

    @Test func theSameBytesAreIdentical() {
        #expect(Self.likeness(Self.text("è\nuno\n"), Self.text("è\nuno\n")) == .identical)
        #expect(Self.likeness(Self.text("a\r\nb\nc"), Self.text("a\r\nb\nc")) == .identical)
    }

    @Test func anAccentWrittenInTwoWaysIsSaid() {
        #expect(Self.likeness(Self.text("caff\u{00E8}\n"), Self.text("caffe\u{0300}\n")) == .unseen)
    }

    @Test func encodingLineEndingsAndFinalNewlineAreSaid() {
        #expect(Self.likeness(Self.text("uno\n"), Self.text("uno\n", encoding: "UTF-8 (BOM)")) == .unseen)
        #expect(Self.likeness(Self.text("uno\ndue\n"), Self.text("uno\r\ndue\r\n")) == .unseen)
        #expect(Self.likeness(Self.text("uno\ndue\n"), Self.text("uno\ndue")) == .unseen)
    }

    @Test func mixedLineEndingsInAnotherOrderAreSaid() {
        #expect(Self.likeness(Self.text("a\r\nb\nc\n"), Self.text("a\nb\r\nc\n")) == .unseen)
    }

    @Test func whatTheOptionsIgnoreIsCalledThat() {
        #expect(Self.likeness(Self.text("  uno\n"), Self.text("uno\n"), DiffOptions(ignoreWhitespace: true)) == .ignoring)
        #expect(Self.likeness(Self.text("uno\n"), Self.text("due\n")) == nil)
    }

    static func diff(_ a: String, _ b: String, context: Int = 3, _ options: DiffOptions = DiffOptions()) -> String {
        UnifiedDiff.render(TextComparison(left: text(a), right: text(b), options: options), context: context, leftLabel: "a", rightLabel: "b")
    }

    @Test func theMissingFinalNewlineIsWrittenAsDiffWritesIt() {
        #expect(Self.diff("1\n2\n", "1\n2") == "--- a\n+++ b\n@@ -1,2 +1,2 @@\n 1\n-2\n+2\n\\ No newline at end of file\n")
        #expect(Self.diff("1\n2", "1\n3") == "--- a\n+++ b\n@@ -1,2 +1,2 @@\n 1\n-2\n\\ No newline at end of file\n+3\n\\ No newline at end of file\n")
        #expect(Self.diff("1\n2", "0\n2") == "--- a\n+++ b\n@@ -1,2 +1,2 @@\n-1\n+0\n 2\n\\ No newline at end of file\n")
        #expect(Self.diff("1\n2", "1\n2\n3\n").contains("-2\n\\ No newline at end of file\n+2\n+3\n"))
        #expect(Self.diff("1\n2\n", "1\n2", DiffOptions(ignoreWhitespace: true)) == "")
    }

    /// `patch` makes B out of A with the text printed.
    @Test func theDiffWorksAsAPatch() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("difform-patch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let pairs = [("1\n2\n", "1\n2"), ("1\n2", "1\n2\n3\n"), ("1\n2\n3", "0\n2\n3"), ("a\nb\nc\nd\ne\nf\ng\nh", "a\nB\nc\nd\ne\nf\ng\nh\n")]
        for (i, (a, b)) in pairs.enumerated() {
            let file = dir.appendingPathComponent("\(i).txt"), patch = dir.appendingPathComponent("\(i).patch")
            try a.write(to: file, atomically: true, encoding: .utf8)
            try Self.diff(a, b).write(to: patch, atomically: true, encoding: .utf8)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/patch")
            p.arguments = ["-s", file.path, patch.path]
            try p.run()
            p.waitUntilExit()
            #expect(p.terminationStatus == 0)
            #expect(try String(contentsOf: file, encoding: .utf8) == b)
        }
    }

    @Test func aContextBelowZeroIsNone() {
        #expect(Self.diff("1\n2\n3\n", "1\nx\n3\n", context: -1) == Self.diff("1\n2\n3\n", "1\nx\n3\n", context: 0))
        #expect(Self.diff("1\n2\n3\n", "1\nx\n3\n", context: 0) == "--- a\n+++ b\n@@ -2,1 +2,1 @@\n-2\n+x\n")
    }

    @Test func aRequestWithALengthBelowZeroHasNoBody() throws {
        let request = try #require(HTTPRequest(Data("POST /v1/status HTTP/1.1\r\nContent-Length: -5\r\n\r\n{}".utf8)))
        #expect(request.path == "/v1/status" && request.body.isEmpty)
        #expect(HTTPRequest(Data("POST /v1/status HTTP/1.1\r\nContent-Length: 5\r\n\r\n{}".utf8)) == nil)
        #expect(HTTPRequest(Data("POST /v1/status HTTP/1.1\r\nContent-Length: 2\r\n\r\n{}".utf8))?.body == Data("{}".utf8))
    }
}
