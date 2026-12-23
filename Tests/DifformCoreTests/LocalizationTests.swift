import Foundation
import Testing

/// The Italian texts against the app's source, read from the repository: every text of the
/// interface has its translation, once, with the same placeholders, and no translation is left of a
/// text the app no longer shows.
@Suite("Italian texts")
struct LocalizationTests {
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Texts that read the same in Italian.
    static let same: Set<String> = ["OK", "Language: English"]

    static func matches(_ pattern: String, in text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
            Range(m.range(at: 1), in: text).map { String(text[$0]) }
        }
    }

    /// A literal as the program sees it: Swift writes `\u{00A0}`, a .strings file `\U00A0`.
    static func plain(_ literal: String) -> String {
        var out = "", rest = Substring(literal)
        while let c = rest.popFirst() {
            guard c == "\\", let kind = rest.popFirst() else { out.append(c); continue }
            switch kind {
            case "n": out.append("\n")
            case "t": out.append("\t")
            case "u", "U":
                if rest.first == "{" { rest.removeFirst() }
                let digits = kind == "u" ? rest.prefix { $0 != "}" } : rest.prefix(4)
                rest = rest.dropFirst(digits.count)
                if rest.first == "}" { rest.removeFirst() }
                if let v = UInt32(digits, radix: 16), let scalar = Unicode.Scalar(v) { out.unicodeScalars.append(scalar) }
            default: out.append(kind)
            }
        }
        return out
    }

    static let source: String = {
        let files = FileManager.default.enumerator(at: root.appendingPathComponent("Sources"), includingPropertiesForKeys: nil)
        return (files?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
            .compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n")
    }()
    static let strings = (try? String(contentsOf: root.appendingPathComponent("Resources/it.lproj/Localizable.strings"), encoding: .utf8)) ?? ""
    static let keys = matches(#"^"((?:[^"\\]|\\.)*)"\s*="#, in: strings).map(plain)

    @Test func everyTextIsTranslatedOnce() {
        #expect(Self.keys.count > 300)
        let used = Set(Self.matches(#"\bLF?\(\s*"((?:[^"\\]|\\.)*)""#, in: Self.source).map(Self.plain))
        #expect(used.count > 300)
        #expect(used.subtracting(Self.keys).subtracting(Self.same).sorted() == [])
        #expect(Dictionary(grouping: Self.keys, by: { $0 }).filter { $1.count > 1 }.keys.sorted() == [])
    }

    @Test func noTranslationIsLeftWithoutItsText() {
        let literals = Set(Self.matches(#""((?:[^"\\\n]|\\.)*)""#, in: Self.source).map(Self.plain))
        #expect(Self.keys.filter { !literals.contains($0) } == [])
    }

    @Test func aTranslationHasThePlaceholdersOfItsText() throws {
        let table = try #require(NSDictionary(contentsOf: Self.root.appendingPathComponent("Resources/it.lproj/Localizable.strings")) as? [String: String])
        func placeholders(_ s: String) -> [String] { Self.matches(#"%(?:\d+\$)?([@d])"#, in: s).sorted() }
        #expect(table.filter { placeholders($0.key) != placeholders($0.value) }.keys.sorted() == [])
    }
}
