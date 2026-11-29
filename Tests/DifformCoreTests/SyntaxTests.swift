import XCTest
@testable import DifformCore

final class SyntaxTests: XCTestCase {
    private func kinds(_ lang: SyntaxLanguage, _ line: String) -> [String: SyntaxKind] {
        var out: [String: SyntaxKind] = [:]
        let chars = Array(line)
        for t in lang.tokens(line) { out[String(chars[t.range])] = t.kind }
        return out
    }

    func testSwift() {
        let k = kinds(.swift, #"let name = "Difform" // the app"#)
        XCTAssertEqual(k["let"], .keyword)
        XCTAssertEqual(k[#""Difform""#], .string)
        XCTAssertEqual(k["// the app"], .comment)
    }

    func testJSONKeysAndValues() {
        let k = kinds(.json, #"  "count": 12, "ok": true, "name": "a""#)
        XCTAssertEqual(k[#""count""#], .key)
        XCTAssertEqual(k["12"], .number)
        XCTAssertEqual(k["true"], .keyword)
        XCTAssertEqual(k[#""a""#], .string)
    }

    func testMarkupTagAndAttribute() {
        let k = kinds(.markup, #"<a href="x.html">link</a>"#)
        XCTAssertEqual(k["<a"], .tag)
        XCTAssertEqual(k["href"], .attribute)
        XCTAssertEqual(k[#""x.html""#], .string)
    }

    func testCommentWinsOverStringInside() {
        let k = kinds(.python, #"# say "hi""#)
        XCTAssertEqual(k[#"# say "hi""#], .comment)
    }

    func testLanguagesFromExtensions() {
        for ext in ["html", "xml", "json", "js", "py", "yaml", "toml", "css", "plist", "srt", "ass", "ini", "csv", "md", "swift", "kt"] {
            XCTAssertNotNil(SyntaxLanguage.forFile("file.\(ext)"), ext)
        }
        XCTAssertNil(SyntaxLanguage.forFile("notes.txt"))
    }

    func testCSVColumns() {
        let tokens = SyntaxLanguage.csv.tokens("a,b,\"c,d\",e")
        XCTAssertEqual(tokens.filter { $0.kind == .meta }.count, 3)
    }
}
