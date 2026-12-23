import Foundation

/// What a row is. `deletion` is a line only in A and `insertion` a line only in B: since 1.7.0 the
/// window calls both 'added', in A or in B, with the + on the side that has the line (Segni-01, the
/// owner's choice); the case names stay, as the tests and the saved files know them.
public enum ChangeKind: String, Codable, Sendable {
    case equal, change, deletion, insertion

    /// The name the agent tools give it.
    public var agentName: String {
        switch self {
        case .equal: return "equal"
        case .change: return "change"
        case .deletion: return "only_in_a"
        case .insertion: return "only_in_b"
        }
    }
}

/// One aligned row of a side-by-side comparison. Equal rows hold one line per side;
/// change rows hold a block of lines on each side (either side may be empty).
public struct DiffRow: Identifiable, Sendable {
    public var id: Int
    public var kind: ChangeKind
    public var left: Range<Int>
    public var right: Range<Int>
    /// The difference the row belongs to (nil for equal rows). In the standard mode every row of a
    /// run of different lines shares one (Blocchi-01); line by line, each row has its own.
    public var changeIndex: Int?
    /// Character ranges (in Characters of each line) that differ, per line of the block, when they
    /// were worked out with the comparison; `TextComparison.highlights(of:)` gives them always.
    var leftHighlights: [[Range<Int>]] = []
    var rightHighlights: [[Range<Int>]] = []
    /// A change row whose word differences are worked out only when it is shown.
    var highlightsPending = false
}

/// Word differences worked out when a row is first shown, kept for the next time. Shared by the
/// copies of one comparison, which never change their rows.
final class HighlightStore: @unchecked Sendable {
    private let lock = NSLock()
    private var rows: [Int: (left: [[Range<Int>]], right: [[Range<Int>]])] = [:]

    func value(_ row: Int, _ make: () -> (left: [[Range<Int>]], right: [[Range<Int>]])) -> (left: [[Range<Int>]], right: [[Range<Int>]]) {
        lock.lock()
        if let kept = rows[row] { lock.unlock(); return kept }
        lock.unlock()
        let made = make()
        lock.lock(); rows[row] = made; lock.unlock()
        return made
    }
}

public struct DiffOptions: Sendable, Equatable {
    public var ignoreWhitespace: Bool
    public var ignoreCase: Bool
    public var wordDiff: Bool
    /// Every changed line is a difference of its own (three changed lines in a row count as
    /// three), instead of one difference per run of different lines.
    public var lineByLine: Bool
    public init(ignoreWhitespace: Bool = false, ignoreCase: Bool = false, wordDiff: Bool = true, lineByLine: Bool = false) {
        self.ignoreWhitespace = ignoreWhitespace
        self.ignoreCase = ignoreCase
        self.wordDiff = wordDiff
        self.lineByLine = lineByLine
    }
}

public struct TextComparison: Sendable {
    // Fixed once compared: the word differences worked out later belong to these rows and texts.
    public private(set) var left: TextDocument
    public private(set) var right: TextDocument
    public private(set) var rows: [DiffRow]
    /// The rows of each difference, in order: one row line by line, the run of different rows
    /// between two equal ones in the standard mode.
    public var differenceRows: [Range<Int>]
    /// Lines only in A, lines only in B, and changed lines (of a changed block, its longer side).
    public var onlyInA: Int
    public var onlyInB: Int
    public var changed: Int
    public private(set) var options: DiffOptions

    /// The first row of each difference.
    public var changeRows: [Int] { differenceRows.map(\.lowerBound) }
    public var changeCount: Int { differenceRows.count }
    /// The differences of kind change: a block with changed lines, also when it has lines only on
    /// one side too.
    public var changedDifferences: Int { differenceRows.indices.filter { kind(ofDifference: $0) == .change }.count }
    /// What the third count says (the owner's 1.7.0 screen test): differences in the standard mode,
    /// where a block can hold many lines, changed lines when every line is a difference of its own.
    public var countsChangedLines: Bool { options.lineByLine }
    public var isIdentical: Bool { changeRows.isEmpty }
    /// The two files aren't the same byte by byte: in their lines, or in what the lines don't show
    /// (encoding, line endings, final newline, an accent written as a character of its own).
    public private(set) var bytesDiffer: Bool
    /// What two texts with no differences to show have in common.
    public enum Likeness: Sendable, Equatable {
        case identical
        /// Their lines differ only in what the options ignore.
        case ignoring
        /// They read the same and are written differently: see `bytesDiffer`.
        case unseen
    }
    /// Nil when there are differences.
    public var likeness: Likeness? {
        guard isIdentical else { return nil }
        return !bytesDiffer ? .identical : left.lines == right.lines ? .unseen : .ignoring
    }
    private let lateHighlights = HighlightStore()

    /// The changed lines whose word differences are worked out with the comparison; past them, a
    /// row's are worked out when it is first shown (the 1.8.0 review: on two very different texts
    /// of 150,000 lines they took two thirds of the time).
    static let eagerHighlightLines = 5_000

    /// The character ranges that differ in each line of a row, on each side.
    public func highlights(of row: DiffRow) -> (left: [[Range<Int>]], right: [[Range<Int>]]) {
        guard row.highlightsPending else { return (row.leftHighlights, row.rightHighlights) }
        return lateHighlights.value(row.id) {
            WordDiff.highlights(left: Array(left.lines[row.left]), right: Array(right.lines[row.right]), ignoreWhitespace: options.ignoreWhitespace)
        }
    }

    public init(left: TextDocument, right: TextDocument, options: DiffOptions = DiffOptions()) {
        self.left = left
        self.right = right
        self.options = options
        let built = TextComparison.build(left: left.lines, right: right.lines, options: options)
        self.rows = built.rows
        self.differenceRows = TextComparison.differences(built.rows)
        let counts = TextComparison.lineCounts(built.rows[...])
        self.onlyInA = counts.onlyInA
        self.onlyInB = counts.onlyInB
        self.changed = counts.changed
        self.bytesDiffer = !left.sameContent(as: right)
    }

    /// The rows of each difference: consecutive rows with the same `changeIndex`.
    static func differences(_ rows: [DiffRow]) -> [Range<Int>] {
        var out: [Range<Int>] = []
        var i = 0
        while i < rows.count {
            guard let ci = rows[i].changeIndex else { i += 1; continue }
            var j = i + 1
            while j < rows.count && rows[j].changeIndex == ci { j += 1 }
            out.append(i..<j)
            i = j
        }
        return out
    }

    /// Lines only in A, only in B, and changed (the longer side of a changed block), in some rows.
    public static func lineCounts(_ rows: ArraySlice<DiffRow>) -> (onlyInA: Int, onlyInB: Int, changed: Int) {
        var a = 0, b = 0, c = 0
        for row in rows {
            switch row.kind {
            case .deletion: a += row.left.count
            case .insertion: b += row.right.count
            case .change: c += max(row.left.count, row.right.count)
            case .equal: break
            }
        }
        return (a, b, c)
    }

    /// The lines a difference covers on each side, all its rows together.
    public func span(ofDifference index: Int) -> (left: Range<Int>, right: Range<Int>)? {
        guard differenceRows.indices.contains(index) else { return nil }
        let r = differenceRows[index]
        let first = rows[r.lowerBound], last = rows[r.upperBound - 1]
        return (first.left.lowerBound..<last.left.upperBound, first.right.lowerBound..<last.right.upperBound)
    }

    /// A difference's kind: that of its rows when they agree, else `change`.
    public func kind(ofDifference index: Int) -> ChangeKind {
        let kinds = Set(rows[differenceRows[index]].map(\.kind))
        return kinds.count == 1 ? kinds.first! : .change
    }

    static func key(_ line: String, _ options: DiffOptions) -> String {
        var s = line
        if options.ignoreWhitespace { s = s.trimmingCharacters(in: .whitespaces) }
        if options.ignoreCase { s = s.lowercased() }
        return s
    }

    static func build(left: [String], right: [String], options: DiffOptions) -> (rows: [DiffRow], Void) {
        var interner = TokenInterner<String>()
        let plain = !options.ignoreWhitespace && !options.ignoreCase
        let a = left.map { interner.id(plain ? $0 : key($0, options)) }
        let b = right.map { interner.id(plain ? $0 : key($0, options)) }
        let runs = DiffEngine.matches(a, b)

        var rows: [DiffRow] = []
        rows.reserveCapacity(max(left.count, right.count) + 16)
        var changeIndex = 0
        var ia = 0, ib = 0
        var eagerLines = 0

        func emitGap(_ aEnd: Int, _ bEnd: Int) {
            guard ia < aEnd || ib < bEnd else { return }
            let blocks = LinePairing.split(left: left, right: right, a: ia..<aEnd, b: ib..<bEnd, options: options)
            // Line by line every row is a difference; otherwise the whole run is one (Blocchi-01).
            let perRow = options.lineByLine
            defer { if !perRow { changeIndex += 1 } }
            for block in perRow ? blocks.flatMap(LinePairing.perLine) : blocks {
                var row = DiffRow(id: rows.count, kind: block.kind, left: block.a, right: block.b, changeIndex: changeIndex)
                if block.kind == .change && options.wordDiff {
                    if eagerLines < eagerHighlightLines {
                        eagerLines += block.a.count + block.b.count
                        let hl = WordDiff.highlights(left: Array(left[block.a]), right: Array(right[block.b]), ignoreWhitespace: options.ignoreWhitespace)
                        row.leftHighlights = hl.left
                        row.rightHighlights = hl.right
                    } else {
                        row.highlightsPending = true
                    }
                }
                rows.append(row)
                if perRow { changeIndex += 1 }
            }
        }

        for run in runs {
            emitGap(run.aStart, run.bStart)
            for k in 0..<run.length {
                rows.append(DiffRow(id: rows.count, kind: .equal, left: (run.aStart + k)..<(run.aStart + k + 1), right: (run.bStart + k)..<(run.bStart + k + 1), changeIndex: nil))
            }
            ia = run.aStart + run.length
            ib = run.bStart + run.length
        }
        emitGap(left.count, right.count)
        return (rows, ())
    }
}

/// Splits a replaced region into change, deletion and insertion blocks by pairing lines
/// that look alike (character bigram similarity), so an edited paragraph shows as a change
/// while a paragraph that disappeared shows as a deletion.
enum LinePairing {
    struct Block { var kind: ChangeKind; var a: Range<Int>; var b: Range<Int> }

    static let similarityThreshold = 0.4
    static let maxCells = 40_000

    /// One block per line: changed lines paired in order, the extra ones of the longer side as
    /// single deleted or inserted lines.
    static func perLine(_ block: Block) -> [Block] {
        switch block.kind {
        case .equal:
            return [block]
        case .deletion:
            return block.a.map { Block(kind: .deletion, a: $0..<($0 + 1), b: block.b) }
        case .insertion:
            return block.b.map { Block(kind: .insertion, a: block.a, b: $0..<($0 + 1)) }
        case .change:
            let paired = min(block.a.count, block.b.count)
            var out = (0..<paired).map { i in
                Block(kind: .change, a: (block.a.lowerBound + i)..<(block.a.lowerBound + i + 1),
                      b: (block.b.lowerBound + i)..<(block.b.lowerBound + i + 1))
            }
            let aRest = (block.a.lowerBound + paired)..<block.a.upperBound
            let bRest = (block.b.lowerBound + paired)..<block.b.upperBound
            out += aRest.map { Block(kind: .deletion, a: $0..<($0 + 1), b: block.b.upperBound..<block.b.upperBound) }
            out += bRest.map { Block(kind: .insertion, a: block.a.upperBound..<block.a.upperBound, b: $0..<($0 + 1)) }
            return out
        }
    }

    static func split(left: [String], right: [String], a: Range<Int>, b: Range<Int>, options: DiffOptions) -> [Block] {
        if a.isEmpty { return [Block(kind: .insertion, a: a, b: b)] }
        if b.isEmpty { return [Block(kind: .deletion, a: a, b: b)] }
        if a.count * b.count > maxCells || (a.count == 1 && b.count == 1) {
            return [Block(kind: .change, a: a, b: b)]
        }
        let la = a.map { Bigrams(TextComparison.key(left[$0], options)) }
        let lb = b.map { Bigrams(TextComparison.key(right[$0], options)) }
        let n = la.count, m = lb.count
        // score[i][j]: best total similarity pairing la[0..<i] with lb[0..<j].
        var score = [Double](repeating: 0, count: (n + 1) * (m + 1))
        var sim = [Double](repeating: 0, count: n * m)
        for i in 0..<n { for j in 0..<m { sim[i * m + j] = la[i].similarity(lb[j]) } }
        for i in 1...n {
            for j in 1...m {
                var best = max(score[(i - 1) * (m + 1) + j], score[i * (m + 1) + j - 1])
                let s = sim[(i - 1) * m + (j - 1)]
                if s >= similarityThreshold { best = max(best, score[(i - 1) * (m + 1) + j - 1] + s) }
                score[i * (m + 1) + j] = best
            }
        }
        var pairs: [(Int, Int)] = []
        var i = n, j = m
        while i > 0 && j > 0 {
            let s = sim[(i - 1) * m + (j - 1)]
            let here = score[i * (m + 1) + j]
            if s >= similarityThreshold && abs(here - (score[(i - 1) * (m + 1) + j - 1] + s)) < 1e-9 {
                pairs.append((i - 1, j - 1)); i -= 1; j -= 1
            } else if abs(here - score[(i - 1) * (m + 1) + j]) < 1e-9 {
                i -= 1
            } else {
                j -= 1
            }
        }
        pairs.reverse()
        if pairs.isEmpty { return [Block(kind: .change, a: a, b: b)] }

        var blocks: [Block] = []
        var ca = 0, cb = 0
        func gap(_ ea: Int, _ eb: Int) {
            let ra = (a.lowerBound + ca)..<(a.lowerBound + ea)
            let rb = (b.lowerBound + cb)..<(b.lowerBound + eb)
            if ra.isEmpty && rb.isEmpty { return }
            if rb.isEmpty { blocks.append(Block(kind: .deletion, a: ra, b: rb)) }
            else if ra.isEmpty { blocks.append(Block(kind: .insertion, a: ra, b: rb)) }
            else { blocks.append(Block(kind: .change, a: ra, b: rb)) }
        }
        var k = 0
        while k < pairs.count {
            let (pa, pb) = pairs[k]
            gap(pa, pb)
            var len = 1
            while k + len < pairs.count, pairs[k + len].0 == pa + len, pairs[k + len].1 == pb + len { len += 1 }
            blocks.append(Block(kind: .change, a: (a.lowerBound + pa)..<(a.lowerBound + pa + len), b: (b.lowerBound + pb)..<(b.lowerBound + pb + len)))
            ca = pa + len; cb = pb + len
            k += len
        }
        gap(a.count, b.count)
        return blocks
    }

    struct Bigrams {
        var set: Set<UInt32>
        var count: Int
        init(_ s: String) {
            var set = Set<UInt32>()
            var prev: UInt16? = nil
            var count = 0
            for u in s.utf16.prefix(2000) {
                if let p = prev { set.insert(UInt32(p) << 16 | UInt32(u)); count += 1 }
                prev = u
            }
            self.set = set
            self.count = count
        }
        func similarity(_ other: Bigrams) -> Double {
            if set.isEmpty && other.set.isEmpty { return 1 }
            if set.isEmpty || other.set.isEmpty { return 0 }
            let inter = set.intersection(other.set).count
            return 2.0 * Double(inter) / Double(set.count + other.set.count)
        }
    }
}

/// Word-level differences inside a change block.
public enum WordDiff {
    static let maxTokens = 6000

    enum TokenClass { case word, space, other }

    struct Token { var text: Substring; var line: Int; var start: Int; var length: Int; var cls: TokenClass }

    static func tokenize(_ lines: [String]) -> [Token] {
        var tokens: [Token] = []
        for (li, line) in lines.enumerated() {
            var offset = 0
            var current = line.startIndex
            var currentStart = 0
            var cls: TokenClass? = nil
            var idx = line.startIndex
            func flush(_ end: String.Index, _ endOffset: Int) {
                if let c = cls, endOffset > currentStart {
                    tokens.append(Token(text: line[current..<end], line: li, start: currentStart, length: endOffset - currentStart, cls: c))
                }
            }
            while idx != line.endIndex {
                let ch = line[idx]
                let c: TokenClass = ch.isLetter || ch.isNumber || ch == "_" ? .word : (ch.isWhitespace ? .space : .other)
                if c != cls || c == .other {
                    flush(idx, offset)
                    current = idx
                    currentStart = offset
                    cls = c
                }
                offset += 1
                idx = line.index(after: idx)
            }
            flush(line.endIndex, offset)
            if li < lines.count - 1 {
                tokens.append(Token(text: "\n", line: li, start: offset, length: 0, cls: .space))
            }
        }
        return tokens
    }

    public static func highlights(left: [String], right: [String], ignoreWhitespace: Bool) -> (left: [[Range<Int>]], right: [[Range<Int>]]) {
        let ta = tokenize(left), tb = tokenize(right)
        var hlA = [[Range<Int>]](repeating: [], count: left.count)
        var hlB = [[Range<Int>]](repeating: [], count: right.count)
        if ta.count > maxTokens || tb.count > maxTokens {
            for (i, l) in left.enumerated() { hlA[i] = l.isEmpty ? [] : [0..<l.count] }
            for (i, l) in right.enumerated() { hlB[i] = l.isEmpty ? [] : [0..<l.count] }
            return (hlA, hlB)
        }
        var interner = TokenInterner<String>()
        let ia = ta.map { interner.id(ignoreWhitespace && $0.cls == .space ? " " : String($0.text)) }
        let ib = tb.map { interner.id(ignoreWhitespace && $0.cls == .space ? " " : String($0.text)) }
        let runs = DiffEngine.matches(ia, ib, maxEditDistance: 1500)
        var matchedA = [Bool](repeating: false, count: ta.count)
        var matchedB = [Bool](repeating: false, count: tb.count)
        for r in runs {
            for k in 0..<r.length { matchedA[r.aStart + k] = true; matchedB[r.bStart + k] = true }
        }
        // A space between two changed tokens on the same line counts as changed, so the
        // highlight reads as one phrase instead of a row of separate words.
        func fill(_ tokens: [Token], _ matched: inout [Bool]) {
            guard tokens.count > 2 else { return }
            for i in 1..<(tokens.count - 1) where matched[i] && tokens[i].cls == .space && tokens[i].length > 0 {
                if !matched[i - 1] && !matched[i + 1] && tokens[i - 1].line == tokens[i].line && tokens[i + 1].line == tokens[i].line {
                    matched[i] = false
                }
            }
        }
        if !ignoreWhitespace {
            fill(ta, &matchedA)
            fill(tb, &matchedB)
        }
        func collect(_ tokens: [Token], _ matched: [Bool], into hl: inout [[Range<Int>]]) {
            for (i, t) in tokens.enumerated() where !matched[i] && t.length > 0 {
                if ignoreWhitespace && t.cls == .space { continue }
                var line = hl[t.line]
                if let last = line.last, last.upperBound == t.start {
                    line[line.count - 1] = last.lowerBound..<(t.start + t.length)
                } else {
                    line.append(t.start..<(t.start + t.length))
                }
                hl[t.line] = line
            }
        }
        collect(ta, matchedA, into: &hlA)
        collect(tb, matchedB, into: &hlB)
        return (hlA, hlB)
    }
}
