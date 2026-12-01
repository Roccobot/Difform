import Foundation

/// A second copy of Difform, for tests, that runs beside the user's own without touching it:
/// started with `DIFFORM_INSTANCE=<name>` (and `open -n`), it keeps its own settings, recent
/// pairs and shortcuts (a defaults domain of its own) and its own support folder, where it writes
/// the file its helpers connect through; the user's copy, its settings and its agent connector
/// stay as they are. The helpers started with the same variable talk to that copy.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum Instance {
    public static let variable = "DIFFORM_INSTANCE"
    /// The separate copy an agent works in when the person chooses it (start_session).
    public static let agentCopy = "agent"

    /// The instance's name, or `nil` for the user's own copy. Only letters, digits, '-' and '_'
    /// are kept (the name ends up in a folder and a defaults domain); a name with none of them is
    /// 'test', so a test copy never falls back on the user's own.
    public static func name(in environment: [String: String]) -> String? {
        guard let raw = environment[variable], !raw.isEmpty else { return nil }
        let kept = String(raw.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "-" || $0 == "_" }
            .map(Character.init).prefix(32))
        return kept.isEmpty ? "test" : kept
    }

    /// This process's instance.
    public static var current: String? { name(in: ProcessInfo.processInfo.environment) }

    /// The folders under Application Support that hold the instance's files.
    public static func supportPath(_ name: String?) -> [String] {
        guard let name else { return ["Difform"] }
        return ["Difform", "Instances", name]
    }

    /// The defaults domain of the instance's settings; `nil` is the app's own (the user's copy).
    public static func defaultsSuite(_ name: String?) -> String? {
        name.map { "\(AgentAPI.bundleIdentifier).instance.\($0)" }
    }
}
