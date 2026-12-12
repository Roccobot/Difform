import AppKit
import Foundation

struct IntegrationError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// The command line tool and Git setup.
enum Integration {
    static var helpersDirectory: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers") }
    static var cliURL: URL { helpersDirectory.appendingPathComponent("difform") }
    static var mcpURL: URL { helpersDirectory.appendingPathComponent("difform-mcp") }

    /// The folders tried for the `difform` link, first writable one wins.
    static var candidateBinDirectories: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [URL(fileURLWithPath: "/opt/homebrew/bin"), URL(fileURLWithPath: "/usr/local/bin"),
                home.appendingPathComponent(".local/bin"), home.appendingPathComponent("bin")]
    }

    static func installCommandLineTool() -> Result<String, Error> {
        let fm = FileManager.default
        guard fm.isExecutableFile(atPath: cliURL.path) else {
            return .failure(IntegrationError(message: L("The command is not inside this copy of Difform. Build the app with 'make' first.")))
        }
        for dir in candidateBinDirectories {
            var isDir: ObjCBool = false
            if !fm.fileExists(atPath: dir.path, isDirectory: &isDir) {
                guard dir.path.hasPrefix(fm.homeDirectoryForCurrentUser.path) else { continue }
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            guard fm.isWritableFile(atPath: dir.path) else { continue }
            let link = dir.appendingPathComponent("difform")
            try? fm.removeItem(at: link)
            do {
                try fm.createSymbolicLink(at: link, withDestinationURL: cliURL)
                return .success(link.path)
            } catch {
                continue
            }
        }
        return .failure(IntegrationError(message: L("No folder of commands can be written by this user. Copy the command from Settings, Integrations.")))
    }

    static func configureGit() -> Result<Void, Error> {
        let tool = cliURL.path
        let settings: [[String]] = [
            ["difftool.difform.cmd", "\"\(tool)\" --wait --label \"$MERGED\" \"$LOCAL\" \"$REMOTE\""],
            ["difftool.difform.trustExitCode", "true"],
            ["difftool.prompt", "false"],
            ["diff.tool", "difform"],
        ]
        for pair in settings {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            p.arguments = ["git", "config", "--global", pair[0], pair[1]]
            let err = Pipe()
            p.standardError = err
            do {
                try p.run()
                p.waitUntilExit()
            } catch {
                return .failure(error)
            }
            if p.terminationStatus != 0 {
                let text = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                return .failure(IntegrationError(message: text.isEmpty ? L("git returned an error.") : text))
            }
        }
        return .success(())
    }

    /// Starts a single Claude Code session with Difform enabled, without registering it
    /// permanently. Quote the compact JSON as a single shell argument.
    static var claudeCodeCommand: String {
        "claude --mcp-config '" + mcpConfig.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static var claudeChannelCommand: String {
        claudeCodeCommand + " --dangerously-load-development-channels server:difform"
    }

    static var mcpJSON: String { encodeMCPConfig(options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) }
    private static var mcpConfig: String { encodeMCPConfig(options: [.withoutEscapingSlashes]) }

    private static func encodeMCPConfig(options: JSONSerialization.WritingOptions) -> String {
        let config = ["mcpServers": ["difform": ["command": mcpURL.path, "args": ["--session"]] as [String: Any]]]
        guard let data = try? JSONSerialization.data(withJSONObject: config, options: options) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
