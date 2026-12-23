import Foundation
import Testing
@testable import DifformCore

@Suite struct FileWritingTests {
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("difform-writing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func file(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Data("one\n".utf8).write(to: url)
        return url
    }

    @Test func aSavedFileKeepsItsTagsDateAndPermissions() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var url = try file("Tagged.txt")
        let created = Date(timeIntervalSince1970: 1_600_000_000)
        try (url as NSURL).setResourceValue(["Red", "Work"], forKey: .tagNamesKey)
        #expect(setxattr(url.path, "com.roccobot.test", "v", 1, 0, 0) == 0)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        var values = URLResourceValues()
        values.creationDate = created
        try url.setResourceValues(values)

        try FileWriting.write(Data("two\n".utf8), to: url)

        #expect(try String(contentsOf: url, encoding: .utf8) == "two\n")
        let after = URL(fileURLWithPath: url.path)
        #expect(try after.resourceValues(forKeys: [.tagNamesKey]).tagNames == ["Red", "Work"])
        #expect(try after.resourceValues(forKeys: [.creationDateKey]).creationDate == created)
        #expect(getxattr(url.path, "com.roccobot.test", nil, 0, 0, 0) == 1)
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    }

    @Test func aSymbolicLinkStaysALink() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let real = try file("Real.txt")
        let link = folder.appendingPathComponent("Link.txt")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        try FileWriting.write(Data("two\n".utf8), to: link)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == real.path)
        #expect(try String(contentsOf: real, encoding: .utf8) == "two\n")
    }

    @Test func aNewFileIsCreatedAndAMissingFolderIsAnError() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let new = folder.appendingPathComponent("New.txt")
        try FileWriting.write(Data("two\n".utf8), to: new)
        #expect(try String(contentsOf: new, encoding: .utf8) == "two\n")
        #expect(throws: (any Error).self) {
            try FileWriting.write(Data(), to: folder.appendingPathComponent("Nowhere/New.txt"))
        }
    }

    @Test func nothingIsLeftNextToTheFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = try file("Alone.txt")
        try FileWriting.write(Data("two\n".utf8), to: url)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["Alone.txt"])
    }
}
