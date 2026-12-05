import Foundation
import Testing
@testable import DifformCore

/// The engine on two big texts (150,000 lines a side, about 13 MB in all, as in the 1.8.0 review):
/// how long the comparison takes and the process's peak resident memory. It runs only with
/// DIFFORM_BENCH set to a scenario, one scenario per process, so each peak is its own:
/// `DIFFORM_BENCH=far swift test --filter ComparisonBench`.
/// Scenarios: `near` (one changed word every 1,000 lines), `far` (every other line changed and
/// lines added or removed every few rows), `far-noword` (the same texts, word differences off).
@Suite("Comparison bench")
struct ComparisonBench {
    static let scenario = ProcessInfo.processInfo.environment["DIFFORM_BENCH"]

    static func texts(far: Bool) -> (String, String) {
        let words = ["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "theta", "kappa", "lambda", "sigma",
                     "riga", "testo", "file", "valore", "nome", "misura", "colore", "carta", "porta", "ponte"]
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        func next() -> Int { seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Int(seed >> 33) }
        var a: [String] = [], b: [String] = []
        a.reserveCapacity(150_000); b.reserveCapacity(150_000)
        for i in 0..<150_000 {
            let line = (0..<6).map { _ in words[next() % words.count] }.joined(separator: " ") + " \(i)"
            a.append(line)
            if far {
                if i % 7 == 3 { continue }                      // a line only in A
                if i % 11 == 5 { b.append("nuova " + line) }    // a line only in B
                b.append(i % 2 == 0 ? line.replacingOccurrences(of: "a", with: "o") : line)
            } else {
                b.append(i % 1000 == 500 ? line + " cambiata" : line)
            }
        }
        return (a.joined(separator: "\n") + "\n", b.joined(separator: "\n") + "\n")
    }

    static func peakResidentMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return kr == KERN_SUCCESS ? Double(info.resident_size_peak) / 1_048_576 : -1
    }

    @Test(.enabled(if: scenario != nil)) func measure() throws {
        let scenario = try #require(Self.scenario)
        let (a, b) = Self.texts(far: scenario != "near")
        let left = TextDocument(title: "a.txt", text: a), right = TextDocument(title: "b.txt", text: b)
        let options = DiffOptions(wordDiff: scenario != "far-noword")
        let start = Date()
        let comparison = TextComparison(left: left, right: right, options: options)
        let seconds = Date().timeIntervalSince(start)
        print(String(format: "BENCH %@: %.2f s, peak %.0f MB, %d rows, %d differences, %d bytes",
                     scenario, seconds, Self.peakResidentMB(), comparison.rows.count, comparison.changeCount, a.utf8.count + b.utf8.count))
    }
}
