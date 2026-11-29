import Foundation

/// A run of equal elements: a[aStart..<aStart+length] == b[bStart..<bStart+length].
public struct MatchRun: Equatable, Sendable {
    public var aStart: Int
    public var bStart: Int
    public var length: Int
}

/// Sequence diff over integer tokens.
///
/// Strategy:
/// 1. trim the common prefix and suffix;
/// 2. anchor on tokens that occur exactly once on each side (patience anchors, longest
///    increasing subsequence) and recurse between anchors;
/// 3. where no anchor exists, run Myers' O(ND) greedy algorithm, capped at `maxEditDistance`;
///    past the cap the region is reported as one replacement, so huge unrelated regions
///    never stall the app.
public enum DiffEngine {
    public static let defaultMaxEditDistance = 2500

    public static func matches(_ a: [Int], _ b: [Int], maxEditDistance: Int = defaultMaxEditDistance) -> [MatchRun] {
        var out: [MatchRun] = []
        var worker = Worker(a: a, b: b, maxD: maxEditDistance)
        worker.solve(0, a.count, 0, b.count, into: &out)
        return coalesce(out)
    }

    static func coalesce(_ runs: [MatchRun]) -> [MatchRun] {
        var sorted = runs.filter { $0.length > 0 }
        sorted.sort { $0.aStart < $1.aStart }
        var result: [MatchRun] = []
        result.reserveCapacity(sorted.count)
        for r in sorted {
            if var last = result.last, last.aStart + last.length == r.aStart, last.bStart + last.length == r.bStart {
                last.length += r.length
                result[result.count - 1] = last
            } else {
                result.append(r)
            }
        }
        return result
    }

    struct Worker {
        let a: [Int]
        let b: [Int]
        let maxD: Int

        mutating func solve(_ aLo0: Int, _ aHi0: Int, _ bLo0: Int, _ bHi0: Int, into out: inout [MatchRun]) {
            var aLo = aLo0, aHi = aHi0, bLo = bLo0, bHi = bHi0
            // Common prefix.
            var p = 0
            while aLo + p < aHi, bLo + p < bHi, a[aLo + p] == b[bLo + p] { p += 1 }
            if p > 0 { out.append(MatchRun(aStart: aLo, bStart: bLo, length: p)) }
            aLo += p; bLo += p
            // Common suffix.
            var s = 0
            while aHi - s > aLo, bHi - s > bLo, a[aHi - s - 1] == b[bHi - s - 1] { s += 1 }
            if s > 0 { out.append(MatchRun(aStart: aHi - s, bStart: bHi - s, length: s)) }
            aHi -= s; bHi -= s
            if aLo == aHi || bLo == bHi { return }

            let anchors = uniqueAnchors(aLo, aHi, bLo, bHi)
            if !anchors.isEmpty {
                var ca = aLo, cb = bLo
                for (ia, ib) in anchors {
                    solve(ca, ia, cb, ib, into: &out)
                    out.append(MatchRun(aStart: ia, bStart: ib, length: 1))
                    ca = ia + 1; cb = ib + 1
                }
                solve(ca, aHi, cb, bHi, into: &out)
                return
            }
            myers(aLo, aHi, bLo, bHi, into: &out)
        }

        /// Tokens unique on both sides, kept in an order increasing on both sides (LIS).
        func uniqueAnchors(_ aLo: Int, _ aHi: Int, _ bLo: Int, _ bHi: Int) -> [(Int, Int)] {
            // Small regions go straight to Myers, which is exact there.
            if (aHi - aLo) + (bHi - bLo) < 64 { return [] }
            var countA: [Int: Int] = [:]
            var posA: [Int: Int] = [:]
            countA.reserveCapacity(aHi - aLo)
            for i in aLo..<aHi {
                countA[a[i], default: 0] += 1
                posA[a[i]] = i
            }
            var countB: [Int: Int] = [:]
            var posB: [Int: Int] = [:]
            for j in bLo..<bHi {
                let t = b[j]
                guard countA[t] == 1 else { continue }
                countB[t, default: 0] += 1
                posB[t] = j
            }
            var pairs: [(Int, Int)] = []
            for (t, c) in countB where c == 1 {
                if let i = posA[t], let j = posB[t] { pairs.append((i, j)) }
            }
            if pairs.isEmpty { return [] }
            pairs.sort { $0.0 < $1.0 }
            // Longest increasing subsequence on the b positions (patience sorting).
            var tails: [Int] = []          // index into pairs
            var prev = [Int](repeating: -1, count: pairs.count)
            for (k, pair) in pairs.enumerated() {
                var lo = 0, hi = tails.count
                while lo < hi {
                    let mid = (lo + hi) / 2
                    if pairs[tails[mid]].1 < pair.1 { lo = mid + 1 } else { hi = mid }
                }
                if lo > 0 { prev[k] = tails[lo - 1] }
                if lo == tails.count { tails.append(k) } else { tails[lo] = k }
            }
            var result: [(Int, Int)] = []
            var k = tails.last ?? -1
            while k >= 0 { result.append(pairs[k]); k = prev[k] }
            return result.reversed()
        }

        /// Myers' greedy algorithm with a stored trace of the V array for backtracking.
        func myers(_ aLo: Int, _ aHi: Int, _ bLo: Int, _ bHi: Int, into out: inout [MatchRun]) {
            let n = aHi - aLo, m = bHi - bLo
            let limit = min(n + m, maxD)
            let offset = limit + 1
            var v = [Int32](repeating: 0, count: 2 * limit + 3)
            var trace: [Int32] = []       // snapshot of v[-d-1 ... d+1] before step d
            var traceStart: [Int] = []
            var found = -1
            outer: for d in 0...limit {
                traceStart.append(trace.count)
                trace.append(contentsOf: v[(offset - d - 1)...(offset + d + 1)])
                var k = -d
                while k <= d {
                    var x: Int
                    if k == -d || (k != d && v[offset + k - 1] < v[offset + k + 1]) {
                        x = Int(v[offset + k + 1])
                    } else {
                        x = Int(v[offset + k - 1]) + 1
                    }
                    var y = x - k
                    while x < n, y < m, a[aLo + x] == b[bLo + y] { x += 1; y += 1 }
                    v[offset + k] = Int32(x)
                    if x >= n && y >= m { found = d; break outer }
                    k += 2
                }
            }
            guard found >= 0 else { return } // too different: one replacement
            var x = n, y = m
            var d = found
            while d >= 0 {
                let base = traceStart[d]
                // snapshot index for diagonal k: base + (k + d + 1)
                func vd(_ k: Int) -> Int { Int(trace[base + k + d + 1]) }
                let k = x - y
                let prevK: Int
                if k == -d || (k != d && vd(k - 1) < vd(k + 1)) { prevK = k + 1 } else { prevK = k - 1 }
                let prevX = d == 0 ? 0 : vd(prevK)
                let prevY = d == 0 ? 0 : prevX - prevK
                let startX = d == 0 ? 0 : (prevK == k + 1 ? prevX : prevX + 1)
                let startY = startX - k
                let runLength = x - startX
                if runLength > 0 {
                    out.append(MatchRun(aStart: aLo + startX, bStart: bLo + startY, length: runLength))
                }
                x = prevX; y = prevY
                d -= 1
                _ = startY
            }
        }
    }
}

/// Maps arbitrary hashable values to dense integer ids shared by both sides.
public struct TokenInterner<T: Hashable> {
    private var ids: [T: Int] = [:]
    public init() {}
    public mutating func id(_ value: T) -> Int {
        if let existing = ids[value] { return existing }
        let next = ids.count
        ids[value] = next
        return next
    }
}
