import XCTest
@testable import DifformCore

final class SavedComparisonTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("difform-saved-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try "uno\ndue\n".write(to: dir.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        try "uno\nDUE\n".write(to: dir.appendingPathComponent("b.txt"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testReferenceFindsBothFiles() throws {
        let save = dir.appendingPathComponent("prova.dre")
        try ReferenceComparison.write(left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"), to: save)
        let sides = try ReferenceComparison.read(save)
        XCTAssertEqual(sides.left, .found(dir.appendingPathComponent("a.txt").resolvingSymlinksInPath()).resolved(sides.left))
        if case .found(let u) = sides.right { XCTAssertEqual(u.lastPathComponent, "b.txt") } else { XCTFail("B not found") }
    }

    func testReferenceFollowsARenamedFile() throws {
        let save = dir.appendingPathComponent("prova.dre")
        try ReferenceComparison.write(left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"), to: save)
        try FileManager.default.moveItem(at: dir.appendingPathComponent("a.txt"), to: dir.appendingPathComponent("a-rinominato.txt"))
        if case .found(let u) = try ReferenceComparison.read(save).left {
            XCTAssertEqual(u.lastPathComponent, "a-rinominato.txt")
        } else { XCTFail("the bookmark should follow the rename") }
    }

    func testReferenceReportsADeletedFile() throws {
        let save = dir.appendingPathComponent("prova.dre")
        try ReferenceComparison.write(left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"), to: save)
        try FileManager.default.removeItem(at: dir.appendingPathComponent("a.txt"))
        guard case .missing(let name, _) = try ReferenceComparison.read(save).left else { return XCTFail("A should be missing") }
        XCTAssertEqual(name, "a.txt")
        // Choosing a new file mends the save.
        try ReferenceComparison.replace(side: true, with: dir.appendingPathComponent("b.txt"), in: save)
        if case .found = try ReferenceComparison.read(save).left {} else { XCTFail("A should be found again") }
    }

    func testPackageKeepsCopiesAndHistoryAndNeverTouchesOriginals() throws {
        let package = dir.appendingPathComponent("prova.difform")
        try PackageComparison.create(at: package, left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"))
        let contents = try PackageComparison.open(package)
        XCTAssertTrue(contents.left.path.hasPrefix(package.path))
        try "uno\ncambiato\n".write(to: contents.left, atomically: true, encoding: .utf8)
        XCTAssertEqual(try PackageComparison.recordHistory(package, action: "edit"), 2)
        XCTAssertEqual(PackageComparison.history(package).count, 2)
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("a.txt"), encoding: .utf8), "uno\ndue\n", "the original stays as it was")
        XCTAssertEqual(PackageComparison.package(containing: contents.left)?.standardizedFileURL, package.standardizedFileURL)
        // Export, twice: the second copy gets a number instead of overwriting.
        let out = dir.appendingPathComponent("esportati")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try PackageComparison.export(package, to: out)
        let second = try PackageComparison.export(package, to: out)
        XCTAssertEqual(second.map(\.lastPathComponent), ["a 2.txt", "b 2.txt"])
        XCTAssertEqual(try String(contentsOf: out.appendingPathComponent("a.txt"), encoding: .utf8), "uno\ncambiato\n")
    }

    /// A package made of a symbolic link holds the file the link leads to, under the link's name.
    func testAPackageOfASymbolicLinkHoldsTheFile() throws {
        for (link, destination) in [("assoluto.txt", dir.appendingPathComponent("a.txt").path), ("relativo.txt", "a.txt")] {
            let url = dir.appendingPathComponent(link)
            try FileManager.default.createSymbolicLink(atPath: url.path, withDestinationPath: destination)
            let package = dir.appendingPathComponent(link + ".difform")
            try PackageComparison.create(at: package, left: url, right: dir.appendingPathComponent("b.txt"))
            let copy = try PackageComparison.open(package).left
            XCTAssertEqual(copy.lastPathComponent, link)
            XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: copy.path)[.type] as? FileAttributeType, .typeRegular)
            try "cambiato\n".write(to: copy, atomically: true, encoding: .utf8)
            XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("a.txt"), encoding: .utf8), "uno\ndue\n")
        }
    }

    /// A package written to lead to a file outside it doesn't open.
    func testAPackageNeverLeadsOutside() throws {
        let package = dir.appendingPathComponent("prova.difform"), manifest = package.appendingPathComponent("manifest.json")
        try PackageComparison.create(at: package, left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"))
        let good = try Data(contentsOf: manifest)
        for name in ["../../b.txt", "..", "", "/etc/hosts"] {
            var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: good) as? [String: Any])
            object["left"] = ["name": name]
            try JSONSerialization.data(withJSONObject: object).write(to: manifest)
            XCTAssertThrowsError(try PackageComparison.open(package), name)
        }
        try good.write(to: manifest)
        XCTAssertNoThrow(try PackageComparison.open(package))
        // The names are right, and the copy is a link to a file outside.
        let copy = package.appendingPathComponent("A/a.txt")
        try FileManager.default.removeItem(at: copy)
        try FileManager.default.createSymbolicLink(at: copy, withDestinationURL: dir.appendingPathComponent("b.txt"))
        XCTAssertThrowsError(try PackageComparison.open(package))
    }

    /// Bivio-11: a saved comparison is never a file or a folder to compare.
    /// The 1.8.0 review: saving over a package removed it first, so a copy that failed lost it.
    func testAFailedSaveLeavesTheOldPackageWhole() throws {
        let package = dir.appendingPathComponent("prova.difform")
        let note = SavedNote(author: "Rocco", person: true, side: "left", line: 1, change: nil, text: "vecchia")
        try PackageComparison.create(at: package, left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"), notes: [note])
        try PackageComparison.recordHistory(package, action: "save")
        XCTAssertThrowsError(try PackageComparison.create(at: package, left: dir.appendingPathComponent("assente.txt"), right: dir.appendingPathComponent("b.txt")))
        let contents = try PackageComparison.open(package)
        XCTAssertEqual(try String(contentsOf: contents.left, encoding: .utf8), "uno\ndue\n")
        XCTAssertEqual(PackageComparison.notes(package), [note])
        XCTAssertEqual(PackageComparison.history(package).count, 2)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted(), ["a.txt", "b.txt", "prova.difform"], "no staging folder left beside it")
    }

    func testANewPackageTakesTheEditsAndTheNotes() throws {
        let package = dir.appendingPathComponent("prova.difform")
        try PackageComparison.create(at: package, left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"))
        let note = SavedNote(author: "Rocco", person: true, side: "right", line: 2, change: nil, text: "nuova")
        try PackageComparison.create(at: package, left: dir.appendingPathComponent("a.txt"), right: dir.appendingPathComponent("b.txt"),
                                     rightText: Data("uno\nmodificato\n".utf8), notes: [note])
        let contents = try PackageComparison.open(package)
        XCTAssertEqual(try String(contentsOf: contents.right, encoding: .utf8), "uno\nmodificato\n")
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("b.txt"), encoding: .utf8), "uno\nDUE\n", "the original stays as it was")
        XCTAssertEqual(PackageComparison.history(package).map { $0["action"] as? String }, ["saved", "unsaved edits"])
        XCTAssertEqual(PackageComparison.notes(package), [note])
    }

    func testSavedComparisonsAreKnownByTheirExtension() {
        for name in ["a.dre", "b.DRE", "c.difform", "d.dif", "e.ref", "f.difref"] {
            XCTAssertTrue(SavedComparisonFile.isSaved(URL(fileURLWithPath: "/tmp/" + name)), name)
        }
        for name in ["a.txt", "b.difformx", "c", "d.md"] {
            XCTAssertFalse(SavedComparisonFile.isSaved(URL(fileURLWithPath: "/tmp/" + name)), name)
        }
        XCTAssertFalse(SavedComparisonFile.isSaved(URL(string: "difform://compare?a=x.dre")!))
    }
}

private extension ReferenceComparison.Side {
    /// Compares found files by their resolved path (the temporary folder is reached via a link).
    func resolved(_ other: ReferenceComparison.Side) -> ReferenceComparison.Side {
        if case .found(let a) = self, case .found(let b) = other, a.resolvingSymlinksInPath().path == b.resolvingSymlinksInPath().path { return other }
        return self
    }

}
