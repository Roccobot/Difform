import AppKit
import DifformCore
import Foundation

/// `difform`: sends files, folders or standard input to Difform.
/// Exit codes: 0 done, 1 the files differ (with --print only), 2 usage or connection error.

let usage = """
usage: difform [options] FILE_A FILE_B
       difform [options] FOLDER_A FOLDER_B
       difform --print [--context N] FILE_A FILE_B
       difform git-setup

Sends two files or two folders to Difform. '-' reads standard input.

options:
  -w, --wait            wait until the comparison window is closed (for git difftool)
  -W, --no-wait         return at once (default)
  -l, --label LABEL     window title instead of the file names
  -p, --print           print a unified diff here instead of opening a window; exits with 1 when
                        the files differ, also only in encoding or line endings
  -c, --context N       lines of context for --print (default 3)
      --ignore-whitespace  with --print, ignore spaces at the start and end of lines
      --version         show the version
  -h, --help            show this help

commands:
  git-setup             make Difform the tool of 'git difftool' (and 'git difftool -d')

environment:
  DIFFORM_INSTANCE=NAME  work with a test copy of Difform started with the same variable, which
                         keeps its own settings and recent comparisons beside your own copy

"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("difform: \(message)\n".utf8))
    exit(2)
}

var args = Array(CommandLine.arguments.dropFirst())
var wait = false
var label: String? = nil
var printMode = false
var context = 3
var ignoreWhitespace = false
var files: [String] = []

if args.first == "git-setup" {
    let tool = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().path
    let settings = [
        ("difftool.difform.cmd", "\"\(tool)\" --wait --label \"$MERGED\" \"$LOCAL\" \"$REMOTE\""),
        ("difftool.difform.trustExitCode", "true"),
        ("difftool.prompt", "false"),
        ("diff.tool", "difform"),
    ]
    for (key, value) in settings {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["git", "config", "--global", key, value]
        do { try p.run(); p.waitUntilExit() } catch { fail("git could not be run: \(error.localizedDescription)") }
        if p.terminationStatus != 0 { fail("git config \(key) failed") }
    }
    print("Git is set up: 'git difftool' opens Difform.")
    exit(0)
}

while !args.isEmpty {
    let a = args.removeFirst()
    switch a {
    case "-w", "--wait": wait = true
    case "-W", "--no-wait": wait = false
    case "-l", "--label":
        guard !args.isEmpty else { fail("--label needs a value") }
        label = args.removeFirst()
    case "-p", "--print": printMode = true
    case "-c", "--context":
        guard !args.isEmpty, let n = Int(args.removeFirst()), n >= 0 else { fail("--context needs a number, 0 or more") }
        context = n
    case "--ignore-whitespace": ignoreWhitespace = true
    case "--version":
        print("difform \(AgentAPI.appVersion)")
        exit(0)
    case "-h", "--help":
        print(usage, terminator: "")
        exit(0)
    case "--":
        files.append(contentsOf: args)
        args.removeAll()
    default:
        if a.hasPrefix("-") && a != "-" { fail("unknown option \(a). Try difform --help.") }
        files.append(a)
    }
}

// Standard input becomes a file (prepended when '-' isn't given).
func readStdinToFile() -> String {
    let data = FileHandle.standardInput.readDataToEndOfFile()
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("difform-stdin-\(UUID().uuidString.prefix(8)).txt")
    do { try data.write(to: url) } catch { fail("standard input could not be saved: \(error.localizedDescription)") }
    return url.path
}

if let dash = files.firstIndex(of: "-") {
    files[dash] = readStdinToFile()
} else if files.count == 1 && isatty(FileHandle.standardInput.fileDescriptor) == 0 {
    files.insert(readStdinToFile(), at: 0)
}

guard files.count == 2 else {
    FileHandle.standardError.write(Data(usage.utf8))
    exit(2)
}

let paths = files.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath).standardizedFileURL.path }
for p in paths where !FileManager.default.fileExists(atPath: p) {
    // git passes /dev/null for a file that doesn't exist on one side.
    if p != "/dev/null" { fail("\(p) does not exist") }
}

if printMode {
    do {
        let a = try TextLoader.load(url: URL(fileURLWithPath: paths[0]))
        let b = try TextLoader.load(url: URL(fileURLWithPath: paths[1]))
        let c = TextComparison(left: a, right: b, options: DiffOptions(ignoreWhitespace: ignoreWhitespace))
        let text = UnifiedDiff.render(c, context: context, leftLabel: files[0], rightLabel: files[1])
        print(text, terminator: "")
        // Nothing to print, and still two different files: said apart from the diff.
        if text.isEmpty && c.bytesDiffer {
            FileHandle.standardError.write(Data("difform: \(c.countsDescription).\n".utf8))
        }
        exit(c.isIdentical && (!c.bytesDiffer || ignoreWhitespace) ? 0 : 1)
    } catch {
        fail(error.localizedDescription)
    }
}

do {
    // The person asks for a comparison: Difform starts even after they quit it (AgentQuit).
    let endpoint = try AgentAPI.ensureRunning(byPerson: true)
    var params: [String: Any] = ["left_path": paths[0], "right_path": paths[1], "activate": true]
    if let label { params["label"] = label }
    if wait { params["wait"] = true }
    _ = try AgentAPI.call("open_comparison", params: params, endpoint: endpoint, timeout: wait ? 60 * 60 * 24 * 30 : 60)
    exit(0)
} catch {
    // Without the local endpoint, Launch Services still opens the files (no label, no waiting).
    let urls = paths.map { URL(fileURLWithPath: $0) }
    if let app = AgentAPI.enclosingAppURL() ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: AgentAPI.bundleIdentifier) {
        let sem = DispatchSemaphore(value: 0)
        NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { _, _ in sem.signal() }
        _ = sem.wait(timeout: .now() + 15)
        if wait { FileHandle.standardError.write(Data("difform: \(error.localizedDescription) The files are open, but waiting isn't possible.\n".utf8)) }
        exit(0)
    }
    fail(error.localizedDescription)
}
