import AppKit
import Testing
@testable import DifformCore

@Suite("Drag and paste")
@MainActor
struct ComparisonInputTests {
    @Test(arguments: [1, 2, 3])
    func filesWinOverPlainText(count: Int) throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let urls = (0..<count).map { URL(fileURLWithPath: "/tmp/Example \($0).txt") }
        let items = urls.map { url in
            let item = NSPasteboardItem()
            item.setString("The text representation", forType: .string)
            item.setString(url.absoluteString, forType: .fileURL)
            return item
        }
        try #require(board.writeObjects(items))
        #expect(ComparisonInput(from: board) == .files(urls))
    }

    @Test func aSelectionContainingAPathRemainsText() {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(ComparisonInput(from: board) == nil)
        board.setString("/tmp/Example.txt", forType: .string)
        #expect(ComparisonInput(from: board) == .text("/tmp/Example.txt"))
    }
}
