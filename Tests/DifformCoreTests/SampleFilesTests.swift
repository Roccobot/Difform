import Foundation
import Testing
@testable import DifformCore

/// The sample files stay as they ship (owner's 1.8.0 notes, B).
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Sample files")
struct SampleFilesTests {
    private func folders() throws -> (URL, URL) {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let source = base.appendingPathComponent("Samples"), copies = base.appendingPathComponent("Copies")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        for (i, name) in SampleFiles.names.enumerated() { try Data("original \(i)\n".utf8).write(to: source.appendingPathComponent(name)) }
        return (source, copies)
    }

    @Test func anEditedCopyIsRestored() throws {
        let (source, copies) = try folders()
        let urls = try #require(SampleFiles.refresh(from: source, into: copies))
        try Data("edited\n".utf8).write(to: urls.0)
        SampleFiles.refresh(from: source, into: copies)
        #expect(try String(contentsOf: urls.0, encoding: .utf8) == "original 0\n")
        #expect(try String(contentsOf: urls.1, encoding: .utf8) == "original 1\n")
    }

    @Test func onlyTheCopiesAreSamples() throws {
        let (source, copies) = try folders()
        let urls = try #require(SampleFiles.refresh(from: source, into: copies))
        #expect(SampleFiles.isSample(urls.0, in: copies))
        #expect(SampleFiles.isSample(copies.appendingPathComponent("../Copies/Sample file 2.txt"), in: copies))
        #expect(!SampleFiles.isSample(source.appendingPathComponent(SampleFiles.names[0]), in: copies))
        #expect(!SampleFiles.isSample(copies.appendingPathComponent("Other.txt"), in: copies))
        #expect(!SampleFiles.isSample(nil, in: copies))
    }
}
