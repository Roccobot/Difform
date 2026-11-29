import Foundation

/// What a piece of code is, for its color.
public enum SyntaxKind: Int, Sendable {
    case comment, string, number, keyword, tag, attribute, key, heading, meta, emphasis
}

/// A small line-by-line highlighter for the languages Difform colors. Each language is a list
/// of regular expressions tried in order; the first to claim a character wins. It reads one
/// line at a time, so constructs spanning several lines (block comments, triple-quoted
/// strings) are colored only on their first line.
public struct SyntaxLanguage: Sendable {
    public let name: String
    struct Rule: @unchecked Sendable {
        let regex: NSRegularExpression
        let kind: SyntaxKind
        /// The capture group to color (0 = the whole match).
        let group: Int
    }
    let rules: [Rule]
    /// CSV: columns get colors in turn instead of rules.
    let columns: Bool

    init(_ name: String, _ rules: [(String, SyntaxKind, Int)], columns: Bool = false) {
        self.name = name
        self.columns = columns
        self.rules = rules.compactMap { pattern, kind, group in
            (try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])).map { Rule(regex: $0, kind: kind, group: group) }
        }
    }

    /// Spans in Character offsets of the line.
    public func tokens(_ line: String) -> [(range: Range<Int>, kind: SyntaxKind)] {
        if line.isEmpty { return [] }
        // UTF-16 offset to Character offset.
        var map = [Int](repeating: 0, count: line.utf16.count + 1)
        var ci = 0, u = 0
        for ch in line {
            let n = ch.utf16.count
            for k in 0..<n { map[u + k] = ci }
            u += n
            ci += 1
        }
        map[u] = ci
        let charCount = ci
        var kinds = [SyntaxKind?](repeating: nil, count: charCount)

        if columns {
            return csvTokens(line)
        }
        let ns = line as NSString
        let whole = NSRange(location: 0, length: ns.length)
        for rule in rules {
            for m in rule.regex.matches(in: line, range: whole) {
                let r = m.range(at: rule.group)
                guard r.location != NSNotFound, r.length > 0 else { continue }
                let a = map[r.location], b = map[r.location + r.length]
                guard a < b else { continue }
                // A match that starts inside an earlier one is part of it (a quote in a comment).
                if kinds[a] != nil { continue }
                for i in a..<b where kinds[i] == nil { kinds[i] = rule.kind }
            }
        }
        var out: [(Range<Int>, SyntaxKind)] = []
        var i = 0
        while i < charCount {
            guard let k = kinds[i] else { i += 1; continue }
            var j = i
            while j < charCount && kinds[j] == k { j += 1 }
            out.append((i..<j, k))
            i = j
        }
        return out
    }

    private func csvTokens(_ line: String) -> [(range: Range<Int>, kind: SyntaxKind)] {
        let separator: Character = line.contains("\t") ? "\t" : (line.filter { $0 == ";" }.count > line.filter { $0 == "," }.count ? ";" : ",")
        let palette: [SyntaxKind] = [.key, .string, .number, .attribute, .tag]
        var out: [(Range<Int>, SyntaxKind)] = []
        var start = 0, column = 0, inQuotes = false
        for (i, ch) in line.enumerated() {
            if ch == "\"" { inQuotes.toggle() }
            if ch == separator && !inQuotes {
                if i > start { out.append((start..<i, palette[column % palette.count])) }
                out.append((i..<(i + 1), .meta))
                column += 1
                start = i + 1
            }
        }
        let end = line.count
        if end > start { out.append((start..<end, palette[column % palette.count])) }
        return out
    }

    // MARK: Languages

    static let dq = #""(?:[^"\\]|\\.)*"?"#
    static let sq = #"'(?:[^'\\]|\\.)*'?"#
    static let num = #"(?<![\w.])-?(?:0x[0-9A-Fa-f_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"#
    static func words(_ list: String) -> String { #"\b(?:"# + list.split(separator: " ").joined(separator: "|") + #")\b"# }

    static let swiftKeywords = "actor any as associatedtype async await break case catch class continue default defer deinit do else enum extension fallthrough false fileprivate final for func guard if import in init inout internal is lazy let mutating nil nonisolated open operator override private protocol public repeat rethrows return self Self some static struct subscript super switch throw throws true try typealias var weak where while"
    static let kotlinKeywords = "abstract as break by catch class companion const constructor continue data do else enum false final for fun get if import in init inline interface internal is lateinit null object open operator out override package private protected public return sealed set super suspend this throw true try typealias val var vararg when where while"
    static let jsKeywords = "async await break case catch class const continue debugger default delete do else export extends false finally for from function if import in instanceof let new null of return static super switch this throw true try typeof undefined var void while with yield"
    static let pyKeywords = "False None True and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield self"

    static let cLike: [(String, SyntaxKind, Int)] = [
        (#"//.*$"#, .comment, 0), (#"/\*.*?(?:\*/|$)"#, .comment, 0),
        (dq, .string, 0), (sq, .string, 0), (num, .number, 0), (#"@\w+"#, .meta, 0),
    ]

    public static let swift = SyntaxLanguage("Swift", cLike + [(words(swiftKeywords), .keyword, 0), (#"\b[A-Z]\w*"#, .tag, 0)])
    public static let kotlin = SyntaxLanguage("Kotlin", cLike + [(words(kotlinKeywords), .keyword, 0), (#"\b[A-Z]\w*"#, .tag, 0)])
    public static let javascript = SyntaxLanguage("JavaScript", cLike + [(#"`(?:[^`\\]|\\.)*`?"#, .string, 0), (words(jsKeywords), .keyword, 0)])
    public static let python = SyntaxLanguage("Python", [
        (#"#.*$"#, .comment, 0), (#"[rbfu]?(?:\"\"\".*?(?:\"\"\"|$)|'''.*?(?:'''|$))"#, .string, 0),
        (#"[rbfu]?"# + dq, .string, 0), (#"[rbfu]?"# + sq, .string, 0), (num, .number, 0),
        (#"@[\w.]+"#, .meta, 0), (words(pyKeywords), .keyword, 0), (#"(?<=\bdef |\bclass )\w+"#, .tag, 0),
    ])
    public static let json = SyntaxLanguage("JSON", [
        (dq + #"(?=\s*:)"#, .key, 0), (dq, .string, 0), (num, .number, 0), (words("true false null"), .keyword, 0),
    ])
    public static let markup = SyntaxLanguage("HTML/XML", [
        (#"<!--.*?(?:-->|$)"#, .comment, 0), (#"<!\[CDATA\[.*?(?:\]\]>|$)"#, .string, 0), (#"<[?!][^>]*>?"#, .meta, 0),
        (#"(</?)([A-Za-z][\w:.-]*)"#, .tag, 2), (#"\s([\w:-]+)(?=\s*=)"#, .attribute, 1),
        (dq, .string, 0), (sq, .string, 0), (#"&[#\w]+;"#, .number, 0), (#"/?>|</?"#, .tag, 0),
    ])
    public static let plist = markup
    public static let yaml = SyntaxLanguage("YAML", [
        (#"(?:^|\s)#.*$"#, .comment, 0), (#"^\s*(?:-\s+)?([^\s#:][^#:]*?)(?=\s*:(?:\s|$))"#, .key, 1),
        (dq, .string, 0), (sq, .string, 0), (num, .number, 0), (words("true false yes no null on off"), .keyword, 0),
        (#"^(?:---|\.\.\.)\s*$"#, .meta, 0), (#"[&*][\w-]+"#, .attribute, 0),
    ])
    public static let toml = SyntaxLanguage("TOML", [
        (#"#.*$"#, .comment, 0), (#"^\s*\[\[?[^\]]*\]\]?"#, .heading, 0), (#"^\s*([\w.\-"']+)(?=\s*=)"#, .key, 1),
        (#"\"\"\".*?(?:\"\"\"|$)"#, .string, 0), (dq, .string, 0), (sq, .string, 0),
        (#"\d{4}-\d\d-\d\d(?:[T ]\d\d:\d\d(?::\d\d)?)?"#, .number, 0), (num, .number, 0), (words("true false"), .keyword, 0),
    ])
    public static let ini = SyntaxLanguage("INI", [
        (#"^\s*[;#].*$"#, .comment, 0), (#"^\s*\[[^\]]*\]"#, .heading, 0), (#"^\s*([^=:;#\s][^=:]*?)(?=\s*[=:])"#, .key, 1),
        (dq, .string, 0), (num, .number, 0), (words("true false yes no on off"), .keyword, 0),
    ])
    public static let css = SyntaxLanguage("CSS", [
        (#"/\*.*?(?:\*/|$)"#, .comment, 0), (#"@[\w-]+"#, .keyword, 0), (#"([\w-]+)(?=\s*:[^:])"#, .key, 1),
        (dq, .string, 0), (sq, .string, 0), (#"#[0-9A-Fa-f]{3,8}\b"#, .number, 0),
        (#"-?\d*\.?\d+(?:px|em|rem|%|vh|vw|s|ms|deg|pt)?\b"#, .number, 0), (#"![\w]+"#, .keyword, 0),
        (#"[.#][\w-]+"#, .tag, 0), (#"::?[\w-]+"#, .attribute, 0),
    ])
    public static let srt = SyntaxLanguage("SRT", [
        (#"^\d+\s*$"#, .number, 0), (#"\d\d:\d\d:\d\d[,.]\d\d\d\s*-->\s*\d\d:\d\d:\d\d[,.]\d\d\d.*$"#, .meta, 0),
        (#"</?[A-Za-z][^>]*>"#, .tag, 0), (#"\{\\[^}]*\}"#, .tag, 0),
    ])
    public static let ass = SyntaxLanguage("ASS", [
        (#"^\s*;.*$"#, .comment, 0), (#"^\s*\[[^\]]*\]"#, .heading, 0), (#"^([\w ]+)(?=:)"#, .key, 1),
        (#"\{[^}]*\}"#, .tag, 0), (#"\d+:\d\d:\d\d\.\d\d"#, .number, 0), (#"\\[Nnh]"#, .attribute, 0),
    ])
    public static let csv = SyntaxLanguage("CSV", [], columns: true)
    public static let markdown = SyntaxLanguage("Markdown", [
        (#"<!--.*?(?:-->|$)"#, .comment, 0), (#"^#{1,6}\s.*$"#, .heading, 0), (#"^\s*```.*$"#, .meta, 0),
        (#"`[^`]+`"#, .string, 0), (#"!?\[[^\]]*\]\([^)]*\)"#, .tag, 0), (#"\*\*[^*]+\*\*|__[^_]+__"#, .emphasis, 0),
        (#"(?<![*\w])\*[^*\s][^*]*\*|(?<![_\w])_[^_\s][^_]*_"#, .emphasis, 0),
        (#"^\s*(?:[-*+]|\d+[.)])\s"#, .keyword, 0), (#"^\s*>.*$"#, .comment, 0), (#"^\s*(?:-{3,}|\*{3,})\s*$"#, .meta, 0),
    ])

    /// The language of a file, from its extension; nil for plain text.
    public static func forFile(_ name: String) -> SyntaxLanguage? {
        switch (name as NSString).pathExtension.lowercased() {
        case "swift": return swift
        case "kt", "kts": return kotlin
        case "js", "mjs", "cjs", "jsx": return javascript
        case "py", "pyw": return python
        case "json", "jsonc", "geojson": return json
        case "html", "htm", "xhtml", "xml", "svg", "xsd", "xsl": return markup
        case "plist": return plist
        case "yaml", "yml": return yaml
        case "toml": return toml
        case "ini", "cfg", "conf", "properties": return ini
        case "css": return css
        case "srt": return srt
        case "ass", "ssa": return ass
        case "csv", "tsv": return csv
        case "md", "markdown": return markdown
        default: return nil
        }
    }
}
