import XCTest
@testable import DifformCore

final class FolderComparisonTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("difform-folders-\(UUID().uuidString)")
        let fm = FileManager.default
        for side in ["A", "B"] { try fm.createDirectory(at: dir.appendingPathComponent("\(side)/sub"), withIntermediateDirectories: true) }
        func write(_ path: String, _ text: String) throws { try text.write(to: dir.appendingPathComponent(path), atomically: true, encoding: .utf8) }
        try write("A/same.txt", "uguale"); try write("B/same.txt", "uguale")
        try write("A/sub/edit.txt", "abcdef"); try write("B/sub/edit.txt", "abcdeF")   // same size, other bytes
        try write("A/longer.txt", "uno"); try write("B/longer.txt", "uno due")
        try write("A/only-a.txt", "a"); try write("B/only-b.txt", "b")
        // Many equal files, so the parallel pass has work for every core.
        for i in 0..<300 { try write("A/sub/f\(i).txt", "riga \(i)"); try write("B/sub/f\(i).txt", "riga \(i)") }
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testStatusesAndSummary() {
        let f = FolderComparison(left: dir.appendingPathComponent("A"), right: dir.appendingPathComponent("B"))
        let items = Dictionary(uniqueKeysWithValues: f.flattened().map { ($0.0.id, $0.0) })
        XCTAssertEqual(items["same.txt"]?.status, .equal)
        XCTAssertEqual(items["sub/edit.txt"]?.status, .different, "same size, different bytes")
        XCTAssertEqual(items["sub"]?.status, .different, "a folder with a changed file is different")
        XCTAssertEqual(items["longer.txt"]?.status, .different)
        XCTAssertEqual(items["only-a.txt"]?.status, .onlyLeft)
        XCTAssertEqual(items["only-b.txt"]?.status, .onlyRight)
        XCTAssertEqual(items["sub/edit.txt"]?.name, "edit.txt")
        XCTAssertEqual(f.summary.equal, 301)
        XCTAssertEqual(f.summary.different, 2)
        XCTAssertEqual(f.summary.unmatched, 2)
        XCTAssertFalse(f.wasCancelled)
    }

    func testProgressAndCancel() {
        let flag = CancelFlag()
        flag.cancel()
        let f = FolderComparison(left: dir.appendingPathComponent("A"), right: dir.appendingPathComponent("B"), cancel: flag)
        XCTAssertTrue(f.wasCancelled)
        XCTAssertTrue(f.root.children.isEmpty, "a cancelled comparison stops before listing")

        var last = FolderProgress()
        let lock = NSLock()
        _ = FolderComparison(left: dir.appendingPathComponent("A"), right: dir.appendingPathComponent("B")) { p in
            lock.lock(); last = p; lock.unlock()
        }
        XCTAssertGreaterThan(last.listed, 0)
    }
}
