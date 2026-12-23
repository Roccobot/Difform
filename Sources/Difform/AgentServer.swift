import AppKit
import DifformCore
import Foundation
import Network
import SwiftUI
import UniformTypeIdentifiers

/// The local endpoint the command line tool and the AI agent connector talk to.
/// It listens on 127.0.0.1 only; every request must carry the token written to a file
/// only this user can read (see AgentAPI.endpointFile).
final class AgentServer: @unchecked Sendable {
    private var listener: NWListener?
    private let token = (0..<4).map { _ in UUID().uuidString.replacingOccurrences(of: "-", with: "") }.joined()
    private let queue = DispatchQueue(label: "com.roccobot.difform.agent-server")

    func start() {
        do {
            let params = NWParameters.tcp
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: .any)
            params.allowLocalEndpointReuse = true
            let listener = try NWListener(using: params)
            listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                guard let self, let listener, self.listener === listener else { return }
                if case .ready = state, let port = listener.port?.rawValue { self.writeEndpoint(port: port) }
            }
            self.listener = listener
            listener.start(queue: queue)
        } catch {
            NSLog("Difform: the agent endpoint could not start: \(error)")
        }
    }

    func stop() {
        queue.sync {
            listener?.stateUpdateHandler = nil
            listener?.cancel()
            listener = nil
            try? FileManager.default.removeItem(at: AgentAPI.endpointFile)
        }
    }

    private func writeEndpoint(port: UInt16) {
        let fm = FileManager.default
        try? fm.createDirectory(at: AgentAPI.supportDirectory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let ep = AgentAPI.Endpoint(port: port, token: token, pid: getpid(), version: version)
        guard let data = try? JSONEncoder().encode(ep) else { return }
        let url = AgentAPI.endpointFile
        fm.createFile(atPath: url.path, contents: data, attributes: [.posixPermissions: 0o600])
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    // MARK: HTTP

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        receive(connection, buffer: Data())
    }

    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            var buffer = buffer
            if let data { buffer.append(data) }
            if buffer.count > 64 << 20 { self.respond(connection, status: 413, body: ["error": "Request too large."]); return }
            if let request = HTTPRequest(buffer) {
                self.handle(request, connection)
            } else if isComplete || error != nil {
                connection.cancel()
            } else {
                self.receive(connection, buffer: buffer)
            }
        }
    }

    private func handle(_ request: HTTPRequest, _ connection: NWConnection) {
        guard request.headers["authorization"] == "Bearer \(token)" else {
            respond(connection, status: 401, body: ["error": "Missing or wrong token."])
            return
        }
        guard request.method == "POST", request.path.hasPrefix("/v1/") else {
            respond(connection, status: 404, body: ["error": "Unknown path."])
            return
        }
        let method = String(request.path.dropFirst(4))
        let params = (try? JSONSerialization.jsonObject(with: request.body)) as? [String: Any] ?? [:]
        let agent = request.headers["x-difform-agent"]
        let helper = request.headers[AgentLease.header.lowercased()].flatMap { $0.isEmpty ? nil : $0 }
        let paramsBox = Box(params)
        let arrived = Date()
        Task { @MainActor in
            let presence = AgentPresence.shared
            let opening = method == "tool_call" && paramsBox.value["name"] as? String == "start_session"
            // The copy that presents the chooser uses this handoff only after the person confirms.
            if method == "agent_begin", let helper {
                presence.heard(helper: helper, agent: agent, at: arrived)
                self.respond(connection, status: 200, body: ["result": ["ok": true]])
                return
            }
            if method == "agent_goodbye" {
                if let helper { presence.goodbye(helper: helper) }
                self.respond(connection, status: 200, body: ["result": ["ok": true]])
                return
            }
            if helper != nil || agent != nil || opening {
                guard let helper, opening || presence.hasConnector(helper) else {
                    self.respond(connection, status: 200, body: ["error": "Start a Difform session first."])
                    return
                }
                if !opening { presence.heard(helper: helper, agent: agent, at: arrived) }
            }
            AppController.shared.agentRequestBegan()
            defer { AppController.shared.agentRequestEnded() }
            do {
                let result = try await AgentHandler.handle(method: method, params: paramsBox.value, agent: agent, helper: helper)
                // A chooser can stay open longer than the lease. Lease only the copy chosen
                // by the person after confirmation; a separate instance leases its own calls.
                if opening, let answer = result as? [String: Any], answer["instance"] != nil,
                   (answer["instance"] as? String) == Instance.current {
                    presence.heard(helper: helper, agent: agent, at: Date())
                }
                self.respond(connection, status: 200, body: ["result": result])
            } catch {
                self.respond(connection, status: 200, body: ["error": error.localizedDescription])
            }
        }
    }

    private func respond(_ connection: NWConnection, status: Int, body: [String: Any]) {
        let data = (try? JSONSerialization.data(withJSONObject: body, options: [.fragmentsAllowed])) ?? Data("{}".utf8)
        var head = "HTTP/1.1 \(status) \(status == 200 ? "OK" : "Error")\r\n"
        head += "Content-Type: application/json\r\nContent-Length: \(data.count)\r\nConnection: close\r\n\r\n"
        var out = Data(head.utf8)
        out.append(data)
        connection.send(content: out, completion: .contentProcessed { _ in connection.cancel() })
    }
}

struct AgentError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// What agents (and the command line tool) can ask the app to do.
@MainActor
enum AgentHandler {
    /// `helper` is the connector's id (AgentLease), handed on to the other copy of Difform.
    static func handle(method: String, params: [String: Any], agent: String?, helper: String? = nil) async throws -> Any {
        if agent != nil && !Prefs.shared.agentConnectorEnabled {
            throw AgentError("The AI agent connector is turned off in Difform's settings.")
        }
        let app = AppController.shared
        let author = agent ?? "Difform"

        func target() throws -> ComparisonWindowController {
            let id = params["comparison_id"] as? String
            guard let c = app.controller(id: id) else {
                throw AgentError(id == nil ? "No comparison is open." : "No comparison has id \(id!).")
            }
            // Live: the comparison the agent acts on comes to the front, so the person sees it.
            let presence = AgentPresence.shared
            if presence.mode.bringsWindowForward, !presence.isHidden(c.model.id) {
                NSApp.activate()
                c.window?.makeKeyAndOrderFront(nil)
                c.model.keepAgentLive()
            }
            return c
        }

        func activity(_ c: ComparisonWindowController, _ message: String) {
            guard let agent else { return }
            c.model.agentActivity = AgentActivity(author: agent, message: message)
            if c.model.agentLive { c.model.keepAgentLive() }
        }

        switch method {
        case "status":
            return ["app": "Difform",
                    "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev",
                    "tools_revision": ToolCatalog.revision,
                    "comparisons": app.controllers.map { describe($0.model) }]

        case "chat_pending":
            // For difform-mcp, a second at a time: what the person wrote in agent-mode panels.
            return app.controllers.compactMap { c -> [String: Any]? in
                let arrived = c.model.agentChat.takePending()
                return arrived.isEmpty ? nil : ["comparison_id": c.model.id, "messages": arrived.map(\.text)]
            }

        case "list_tools":
            // The one list of agent tools; difform-mcp relays it to the agent.
            return ["tools": ToolCatalog.tools, "revision": ToolCatalog.revision, "instructions": ToolCatalog.instructions]

        case "tool_call":
            // An agent's tool call, by the tool's name: only the tools in the list can run.
            let name = params["name"] as? String ?? ""
            guard let toolMethod = ToolCatalog.method(forTool: name) else {
                throw AgentError("Difform has no tool named '\(name)'. Read tools/list again for the current tools.")
            }
            return try await handle(method: toolMethod, params: params["arguments"] as? [String: Any] ?? [:], agent: agent, helper: helper)

        case "list_comparisons":
            return app.controllers.map { describe($0.model) }

        case "open_comparison":
            let left = try source(params, "left")
            let right = try source(params, "right")
            let place = AgentPresence.shared.mode.opening(activateRequested: params["activate"] as? Bool ?? true)
            let c = app.openComparison(left: left, right: right, label: params["label"] as? String, activate: place.activate,
                                       visible: place.onScreen, byAgent: agent != nil)
            adopt(c)
            if let agent { c.model.agentActivity = AgentActivity(author: agent, message: L("opened this comparison")) }
            try await waitForResult(c.model)
            if params["wait"] as? Bool == true {
                await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                    c.model.onClose.append { cont.resume() }
                }
                return ["comparison_id": c.model.id, "closed": true]
            }
            return describe(c.model)

        case "wait_closed":
            let c = try target()
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                c.model.onClose.append { cont.resume() }
            }
            return ["closed": true]

        case "get_differences":
            let c = try target()
            try await waitForResult(c.model)
            let format = params["format"] as? String ?? "structured"
            if let f = c.model.folderComparison {
                return folderResult(f, filter: params["filter"] as? String)
            }
            guard let t = c.model.textComparison else { throw AgentError("This comparison has no text result yet.") }
            activity(c, L("is reading the differences"))
            switch format {
            case "unified":
                // The summary too: the diff is empty also for two files that differ only in what it
                // doesn't show.
                return ["comparison_id": c.model.id, "summary": c.model.subtitle, "unified_diff": UnifiedDiff.render(t, context: params["context"] as? Int ?? 3, leftLabel: t.left.path ?? t.left.title, rightLabel: t.right.path ?? t.right.title)]
            case "summary":
                return describe(c.model)
            default:
                let max = params["max_lines_per_side"] as? Int ?? 200
                let list = t.summaries(maxLinesPerSide: max).map { s -> [String: Any] in
                    ["index": s.index, "kind": s.kind.agentName,
                     "left_start": s.leftStart, "left_count": s.leftCount,
                     "right_start": s.rightStart, "right_count": s.rightCount,
                     "left_text": s.leftText, "right_text": s.rightText,
                     "lines_only_in_a": s.onlyInA, "lines_only_in_b": s.onlyInB, "changed_lines": s.changed]
                }
                var out = describe(c.model)
                out["differences"] = list
                return out
            }

        case "go_to_difference":
            let c = try target()
            try await waitForResult(c.model)
            guard let index = params["index"] as? Int, index >= 0, index < c.model.changeCount else {
                throw AgentError("index must be between 0 and \(max(0, c.model.changeCount - 1)).")
            }
            c.model.select(change: index, scroll: params["scroll"] as? Bool ?? true)
            c.model.agentFocus = index
            activity(c, (params["message"] as? String) ?? LF("is looking at difference %d", index + 1))
            // Out of sight the window stays off the screen.
            if !AgentPresence.shared.isHidden(c.model.id) { c.window?.orderFront(nil) }
            return ["comparison_id": c.model.id, "index": index]

        case "go_to_line":
            let c = try target()
            guard let line = params["line"] as? Int else { throw AgentError("line is required.") }
            c.model.goToLine(line, rightSide: (params["side"] as? String) == "right")
            activity(c, LF("is looking at line %d", line))
            return ["ok": true]

        case "add_note":
            let c = try target()
            try await waitForResult(c.model)
            guard let text = params["text"] as? String, !text.isEmpty else { throw AgentError("text is required.") }
            var changeIndex = params["difference_index"] as? Int
            var side = params["side"] as? String
            var line = params["line"] as? Int
            if changeIndex == nil, let line, let t = c.model.textComparison {
                // Attach to the difference that holds this line, when there is one.
                let target = line - 1
                if let row = t.rows.first(where: { ($0.kind != .equal) && (side == "right" ? $0.right : $0.left).contains(target) }) {
                    changeIndex = row.changeIndex
                }
            }
            if let ci = changeIndex, ci < 0 || ci >= c.model.changeCount { throw AgentError("difference_index is out of range.") }
            // A note given only a difference gets its first line, so it keeps its place when the
            // differences are numbered again.
            if let ci = changeIndex, line == nil, let t = c.model.textComparison,
               let anchor = NotePlacement.line(ofDifference: t.differenceRows[ci], in: t.rows) {
                side = anchor.side; line = anchor.line
            }
            // A row has one note at most on each side (the owner's 1.6.2 round, B, and 1.7.0 round).
            if let row = c.model.noteRow(change: changeIndex, side: side, line: line),
               let existing = c.model.note(above: row, side: side) {
                throw AgentError("That line already has a note on this side (note_id \(existing.id)): a row has one note at most on A and one on B. Remove it with remove_note first, note the other side, or note another line.")
            }
            let note = AgentNote(id: String(UUID().uuidString.prefix(8)).lowercased(), changeIndex: changeIndex, side: side, line: line, text: text, author: author)
            c.model.addNote(note)
            if let ci = changeIndex { c.model.select(change: ci); c.model.agentFocus = ci }
            activity(c, L("left a note"))
            return ["note_id": note.id, "difference_index": changeIndex as Any]

        case "list_notes":
            let c = try target()
            return c.model.notes.map { note -> [String: Any] in
                ["note_id": note.id, "difference_index": note.changeIndex as Any, "author": note.author, "text": note.text,
                 "side": note.side as Any, "line": note.line as Any, "person": note.person,
                 "highlights": note.marks.map { ["side": $0.side, "line": $0.line] }]
            }

        case "remove_note":
            let c = try target()
            guard let id = params["note_id"] as? String else { throw AgentError("note_id is required.") }
            c.model.removeNote(id)
            return ["ok": true]

        case "clear_notes":
            let c = try target()
            c.model.clearNotes()
            c.model.agentFocus = nil
            return ["ok": true]

        case "apply_difference":
            let c = try target()
            try await waitForResult(c.model)
            guard let index = params["index"] as? Int, index >= 0, index < c.model.changeCount else {
                throw AgentError("index must be between 0 and \(max(0, c.model.changeCount - 1)).")
            }
            let actions: [String: MergeAction] = ["copy_to_left": .copyToLeft, "copy_to_right": .copyToRight,
                                                  "keep_both_left_first": .keepBothAThenB, "keep_both_right_first": .keepBothBThenA]
            guard let name = params["action"] as? String, let action = actions[name] else {
                throw AgentError("action must be copy_to_left, copy_to_right, keep_both_left_first or keep_both_right_first.")
            }
            guard c.model.editingUnlocked else {
                throw AgentError("The files are read-only in the window: call set_edit_mode with mode semi_manual first.")
            }
            c.model.apply(action, change: index)
            activity(c, action.actionName)
            try await waitForResult(c.model)
            var out = describe(c.model)
            out["unsaved"] = c.model.isDirty
            out["note"] = "The change is in the window, not saved yet: call save to write it."
            return out

        case "set_edit_mode":
            let c = try target()
            let modes: [String: EditMode] = ["read_only": .locked, "semi_manual": .limited]
            guard let name = params["mode"] as? String, let mode = modes[name] else {
                throw AgentError("mode must be read_only or semi_manual.")
            }
            c.model.setEditMode(mode)
            activity(c, mode.title)
            return ["mode": name, "editing_unlocked": c.model.editingUnlocked]

        case "save":
            let c = try target()
            let sides: [String: Side?] = ["both": nil, "left": .left, "right": .right]
            let name = params["side"] as? String ?? "both"
            guard let side = sides[name] else { throw AgentError("side must be both, left or right.") }
            let needsFile = (side != .right && c.model.pending(.left) && c.model.left?.url == nil)
                || (side != .left && c.model.pending(.right) && c.model.right?.url == nil)
            if needsFile { throw AgentError("A side to save is a text with no file: the person has to choose where to save it.") }
            if c.model.writesSamples(only: side) { throw AgentError("The sample files can't be changed: they stay as they ship, and their comparison isn't saved either.") }
            // An encoding that lacks a character is said to the agent, not asked to the person.
            c.model.applyEditors()
            if side != .right, c.model.leftDirty, let text = c.model.texts?.left { _ = try ComparisonModel.bytes(of: text) }
            if side != .left, c.model.rightDirty, let text = c.model.texts?.right { _ = try ComparisonModel.bytes(of: text) }
            guard c.model.save(in: c.window, only: side) else { throw AgentError("Saving failed.") }
            try await waitForResult(c.model)
            activity(c, side == nil ? L("Both files updated") : (side == .left ? L("File A updated") : L("File B updated")))
            var out = describe(c.model)
            out["unsaved"] = c.model.isDirty
            return out

        case "agent_mode":
            // Opens (or closes) the chat panel; with no comparison open, an empty window is made.
            let c: ComparisonWindowController
            if let found = app.controller(id: params["comparison_id"] as? String) { c = found }
            else { c = app.openComparison(left: nil, right: nil, activate: true, byAgent: true) }
            if params["on"] as? Bool ?? true {
                NSApp.activate()
                c.window?.makeKeyAndOrderFront(nil)
                c.model.agentChat.open(agent: author)
                if let text = params["message"] as? String, !text.isEmpty { c.model.agentChat.agentSays(text) }
            } else {
                c.model.agentChat.close(byPerson: false)
            }
            return ["agent_mode": c.model.agentChat.isOpen, "comparison_id": c.model.id]

        case "send_message":
            let c = try target()
            guard let text = params["text"] as? String, !text.isEmpty else { throw AgentError("text is required.") }
            if !c.model.agentChat.isOpen { c.model.agentChat.open(agent: author) }
            c.model.agentChat.agentSays(text)
            return ["ok": true]

        case "wait_for_message":
            let c = try target()
            guard c.model.agentChat.isOpen else {
                return ["messages": [], "agent_mode": false, "note": "The person closed agent mode: stop waiting."]
            }
            let seconds = min(45, max(1, params["timeout_seconds"] as? Double ?? 45))
            let arrived = await c.model.agentChat.waitForPerson(seconds: seconds)
            let open = c.model.agentChat.isOpen
            return ["messages": arrived.map(\.text), "agent_mode": open,
                    "note": open ? (arrived.isEmpty ? "Nothing yet: call wait_for_message again." : "Do what they ask, answer with send_message, then wait again.")
                                 : "The person closed agent mode: stop waiting."]

        case "start_session":
            // Bivio: the person chooses the copy, the mode and the chat in a window of its own.
            let preset = SessionChooser.lastChoice.opening.preselected(copy: params["copy"] as? String, mode: params["mode"] as? String,
                                                               chat: params["chat"] as? Bool, conversation: params["conversation"] as? String)
            // The person asked for Difform: if it was finishing an agent's work after they quit,
            // it comes back as it was before (AgentQuit).
            app.leaveBackground()
            guard let choice = await SessionChooser.ask(agent: author, preset: preset) else { return ["cancelled": true] }
            // conversation, if an older client still sends it, is ignored: the chat always
            // continues this conversation (the owner's choice of 2026-12-06).
            var out: [String: Any] = ["copy": choice.copy.rawValue, "mode": choice.mode.rawValue, "chat": choice.chat]
            // This copy is the one showing the window; the separate one is the agent's own.
            let instance = choice.copy == .separate ? Instance.agentCopy : Instance.current
            out["instance"] = instance ?? NSNull()
            var steps: [(String, [String: Any])] = [("set_agent_mode", ["mode": choice.mode.rawValue])]
            if choice.chat {
                // The greeting names the agent, so it is visible even in an empty window, where
                // there is no path bar (the owner's choice of 2026-12-06). author is already
                // AgentNames.display.
                steps.append(("agent_mode", ["on": true, "message": LF("%@ is connected", author)]))
                out["note"] = "The chat panel already greets the person in your name: don't greet them again. Read what they write with wait_for_message now (or as channel messages), and answer with send_message."
            }
            if instance == Instance.current {
                for (method, stepParams) in steps {
                    if let answer = try await handle(method: method, params: stepParams, agent: agent, helper: helper) as? [String: Any],
                       let id = answer["comparison_id"] { out["comparison_id"] = id }
                }
            } else {
                let endpoint = try await OtherCopy.reach(instance)
                _ = try await OtherCopy.call("agent_begin", [:], agent: agent, helper: helper, on: endpoint)
                for (method, stepParams) in steps {
                    if let answer = try await OtherCopy.call(method, stepParams, agent: agent, helper: helper, on: endpoint) as? [String: Any],
                       let id = answer["comparison_id"] { out["comparison_id"] = id }
                }
            }
            return out

        case "end_session":
            if let helper { AgentPresence.shared.goodbye(helper: helper) }
            return ["ok": true]

        case "set_agent_mode":
            guard let mode = (params["mode"] as? String).flatMap(AgentWorkMode.init(rawValue:)) else {
                throw AgentError("mode must be headless, live or visible.")
            }
            AgentPresence.shared.set(mode)
            if mode != .live { app.controllers.forEach { $0.model.agentLive = false } }
            return ["mode": mode.rawValue]

        case "screenshot":
            // The window drawn by Difform itself, so out of sight too; a sheet on it is drawn over it.
            let window: NSWindow?
            if params["target"] as? String == "settings" {
                window = app.settingsWindowForAgent(tab: params["tab"] as? String ?? "general",
                                                    onScreen: AgentPresence.shared.mode.showsNewWindows)
                try await Task.sleep(for: .milliseconds(400))
            } else {
                window = try target().window
            }
            guard let data = Screenshot.pngData(window), let image = NSBitmapImageRep(data: data) else {
                throw AgentError("Difform could not draw that window.")
            }
            var out: [String: Any] = ["image_base64": data.base64EncodedString(), "mime_type": "image/png",
                                      "width": image.pixelsWide, "height": image.pixelsHigh]
            if let path = params["path"] as? String {
                guard path.hasPrefix("/") else { throw AgentError("path must be an absolute path.") }
                var url = URL(fileURLWithPath: path)
                if url.pathExtension.lowercased() != "png" { url = url.appendingPathExtension("png") }
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url)
                out["path"] = url.path
            }
            return out

        case "save_comparison":
            let c = try target()
            guard let path = params["path"] as? String, path.hasPrefix("/") else { throw AgentError("path must be an absolute path.") }
            let asPackage = (params["format"] as? String ?? "reference") == "package"
            var url = URL(fileURLWithPath: path)
            let ext = asPackage ? PackageComparison.fileExtension : ReferenceComparison.fileExtension
            if url.pathExtension.lowercased() != ext { url = url.appendingPathExtension(ext) }
            try c.model.saveComparison(to: url, asPackage: asPackage)
            activity(c, LF("Comparison saved as %@", url.lastPathComponent))
            return ["saved": url.path, "format": asPackage ? "package" : "reference"]

        case "open_saved_comparison":
            guard let path = params["path"] as? String else { throw AgentError("path is required.") }
            let url = URL(fileURLWithPath: path)
            if ReferenceComparison.readableExtensions.contains(url.pathExtension.lowercased()) {
                let sides = try ReferenceComparison.read(url)
                for (letter, side) in [("A", sides.left), ("B", sides.right)] {
                    if case .missing(let name, let last) = side {
                        throw AgentError("Can't find file \(letter) (\(name)), last at \(last). The person can recover it, choose a new file or delete this save: tell them.")
                    }
                }
            }
            let place = AgentPresence.shared.mode.opening()
            guard let c = app.openSaved(url, interactive: false, activate: place.activate, visible: place.onScreen, byAgent: true) else {
                throw AgentError("\(url.lastPathComponent) could not be opened.")
            }
            adopt(c)
            try await waitForResult(c.model)
            if let agent { c.model.agentActivity = AgentActivity(author: agent, message: L("opened this comparison")) }
            var out = describe(c.model)
            out["package"] = c.model.package?.path
            return out

        case "export_files":
            let c = try target()
            guard let folder = params["folder"] as? String, folder.hasPrefix("/") else { throw AgentError("folder must be an absolute path.") }
            let out = try c.model.exportPackage(to: URL(fileURLWithPath: folder, isDirectory: true))
            activity(c, LF("Exported to %@", (folder as NSString).lastPathComponent))
            return ["exported": out.map(\.path)]

        case "set_appearance":
            let choices: [String: AppearanceChoice] = ["light": .light, "dark": .dark, "system": .system]
            guard let name = params["theme"] as? String, let choice = choices[name] else {
                throw AgentError("theme must be light, dark or system.")
            }
            Prefs.shared.appearance = choice
            ToastCenter.shared.show(choice == .system ? L("macOS theme") : choice.title,
                                    symbol: choice == .light ? "sun.max" : (choice == .dark ? "moon" : "circle.lefthalf.filled"))
            return ["theme": name]

        case "set_language":
            let choices: [String: LanguageChoice] = ["english": .en, "italian": .it, "system": .system]
            guard let name = params["language"] as? String, let choice = choices[name] else {
                throw AgentError("language must be english, italian or system.")
            }
            Prefs.shared.language = choice
            app.languageChanged()
            return ["language": name, "interface": Localization.code]

        case "show_tour":
            let c = try target()
            let step = params["step"] as? Int ?? 1
            guard (0...Tour.steps.count).contains(step) else { throw AgentError("step must be from 0 to \(Tour.steps.count).") }
            c.window?.makeKeyAndOrderFront(nil)
            NSApp.activate()
            c.model.tourStep = step == 0 ? nil : step - 1
            return ["step": step, "steps": Tour.steps.count, "title": step == 0 ? "" : Tour.steps[step - 1].title]

        case "set_status":
            let c = try target()
            let text = params["text"] as? String ?? ""
            c.model.agentActivity = text.isEmpty ? nil : AgentActivity(author: author, message: text)
            return ["ok": true]

        case "swap_sides":
            let c = try target()
            c.model.swap()
            activity(c, L("swapped A and B"))
            try await waitForResult(c.model)
            return describe(c.model)

        case "reload_comparison":
            // Try again in the window: the files once more (unsaved edits stay, as reload keeps them).
            let c = try target()
            c.model.reload()
            try await waitForResult(c.model)
            return describe(c.model)

        case "check_for_updates":
            #if APPSTORE
            throw AgentError("The Mac App Store updates this edition of Difform.")
            #else
            guard Updater.shared.canCheckForUpdates else {
                throw AgentError("Updates can't be checked now: a check is under way, or this copy has no update key or runs as a test instance.")
            }
            Updater.shared.checkForUpdates(nil)
            return ["ok": true]
            #endif

        case "set_options":
            let p = Prefs.shared
            if let v = params["ignore_whitespace"] as? Bool { p.ignoreWhitespace = v }
            if let v = params["view_mode"] as? String { p.viewMode = v == "unified" ? .unified : .blocks }
            if let v = params["minimap"] as? String, let m = MinimapPosition(rawValue: v) { p.minimapPosition = m }
            if let v = params["collapse_unchanged"] as? Bool { p.collapseUnchanged = v }
            if let v = params["wrap_lines"] as? Bool { p.wrapLines = v }
            if let v = params["show_invisibles"] as? Bool { p.showInvisibles = v }
            if let v = params["line_by_line"] as? Bool { p.lineByLine = v }
            let ab: [String: ABAssignment] = ["date": .olderLeft, "name": .alphabeticalLeft, "size": .smallerLeft]
            if let v = params["ab_assignment"] as? String, let a = ab[v] { p.abAssignment = a }
            if let v = params["multi_drop"] as? String { p.multiDrop = v == "first_two" ? .firstTwo : .ignore }
            if let v = params["multi_drop_pick"] as? String, let pick = MultiDropPick(rawValue: v) { p.multiDropPick = pick }
            if let v = params["open_as_tabs"] as? Bool { p.preferTabs = v }
            if let v = params["open_pasted_in_free_editing"] as? Bool { p.openPastedInFreeEditing = v }
            if let v = params["wrap_around"] as? Bool { p.wrapAround = v }
            return ["ignore_whitespace": p.ignoreWhitespace, "view_mode": p.viewMode == .unified ? "unified" : "side_by_side",
                    "minimap": p.minimapPosition.rawValue, "collapse_unchanged": p.collapseUnchanged, "wrap_lines": p.wrapLines,
                    "line_by_line": p.lineByLine, "ab_assignment": ab.first { $0.value == p.abAssignment }?.key ?? "date",
                    "multi_drop": p.multiDrop == .firstTwo ? "first_two" : "ignore", "multi_drop_pick": p.multiDropPick.rawValue,
                    "open_as_tabs": p.preferTabs, "open_pasted_in_free_editing": p.openPastedInFreeEditing, "wrap_around": p.wrapAround]

        case "paste_text":
            let c = try target()
            guard let text = params["text"] as? String else { throw AgentError("text is required.") }
            guard c.model.isStartScreen else { throw AgentError("paste_text works on a start screen (a window with an empty side): open one with close_comparison or a new window.") }
            guard PastedTexts.usableText(text) != nil else { throw AgentError("The text is empty.") }
            let origin: ComparisonModel.PasteOrigin
            switch params["side"] as? String {
            case "left": origin = .side(.left)
            case "right": origin = .side(.right)
            default: origin = .agent
            }
            c.model.pasteText(text, origin: origin)
            activity(c, L("pasted a text"))
            try await waitForResult(c.model)
            var out = describe(c.model)
            out["edit_mode"] = c.model.editMode.rawValue
            return out

        case "replace_side":
            let c = try target()
            guard let path = params["path"] as? String, let sideName = params["side"] as? String else { throw AgentError("side and path are required.") }
            let url = URL(fileURLWithPath: path)
            guard TextLoader.isComparable(url) else { throw AgentError("Difform compares only text files and folders.") }
            let side: Side = sideName == "right" ? .right : .left
            if c.model.pending(side) && params["discard_edits"] as? Bool != true {
                throw AgentError("That side has unsaved edits: call save first, or replace_side with discard_edits true to drop them.")
            }
            c.model.putFile(url, on: side)
            activity(c, LF("loaded %@ on %@", url.lastPathComponent, side == .left ? "A" : "B"))
            try await waitForResult(c.model)
            return describe(c.model)

        case "list_recent_comparisons":
            return ["recent": RecentPairs.shared.available(limit: RecentPairs.inMenu).enumerated().map { i, p in
                var e: [String: Any] = ["index": i, "left": p.left, "right": p.right, "folders": p.isFolder]
                if let pkg = p.package { e["package"] = pkg }
                return e
            }]

        case "open_recent_comparison", "remove_recent_comparison":
            let list = RecentPairs.shared.available(limit: RecentPairs.inMenu)
            guard let i = params["index"] as? Int, list.indices.contains(i) else { throw AgentError("index must be one from list_recent_comparisons.") }
            let pair = list[i]
            if method == "remove_recent_comparison" {
                RecentPairs.shared.remove(pair)
                return ["removed": ["left": pair.left, "right": pair.right]]
            }
            if let package = pair.package {
                return try await handle(method: "open_saved_comparison", params: ["path": package], agent: agent, helper: helper)
            }
            return try await handle(method: "open_comparison",
                                    params: ["left_path": pair.left, "right_path": pair.right], agent: agent, helper: helper)

        case "clear_recent_comparisons":
            RecentPairs.shared.clear()
            return ["ok": true]

        case "load_test_files":
            guard let samples = AppController.copySamples() else { throw AgentError("The sample files can't be copied.") }
            let place = AgentPresence.shared.mode.opening()
            let c = AppController.shared.openComparison(left: .file(samples.0), right: .file(samples.1),
                                                        activate: place.activate, visible: place.onScreen, byAgent: true)
            adopt(c)
            try await waitForResult(c.model)
            return describe(c.model)

        case "check_file_associations":
            var out: [String: Any] = [:]
            for (id, ext) in [("com.roccobot.difform.reference", ReferenceComparison.fileExtension), ("com.roccobot.difform.package", PackageComparison.fileExtension)] {
                guard let type = UTType(id) else { continue }
                if params["fix"] as? Bool == true {
                    try? await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: type)
                }
                out[ext] = NSWorkspace.shared.urlForApplication(toOpen: type)?.path ?? "none"
            }
            out["this_app"] = Bundle.main.bundlePath
            return out

        case "debug_key" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: a key press as the keyboard would send it, through the normal path.
            let c = try target()
            c.window?.makeKeyAndOrderFront(nil)
            var flags: NSEvent.ModifierFlags = []
            let mods = params["modifiers"] as? [String] ?? []
            if mods.contains("cmd") { flags.insert(.command) }
            if mods.contains("ctrl") { flags.insert(.control) }
            if mods.contains("shift") { flags.insert(.shift) }
            if mods.contains("opt") { flags.insert(.option) }
            let chars = params["characters"] as? String ?? ""
            // sheet: true sends the key to the sheet on the window, or to the alert that holds the
            // whole app (an alert's buttons).
            let receiver = params["sheet"] as? Bool == true ? c.window?.attachedSheet ?? NSApp.modalWindow : c.window
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                                               windowNumber: receiver?.windowNumber ?? 0, context: nil, characters: chars,
                                               charactersIgnoringModifiers: chars, isARepeat: false, keyCode: UInt16(params["key_code"] as? Int ?? 0)) else {
                throw AgentError("bad key")
            }
            // An app in the background has no key window, so the key goes straight to the
            // sheet's button that has it as its key equivalent, as the keyboard would reach it.
            if params["sheet"] as? Bool == true {
                func button(in view: NSView) -> NSButton? {
                    if let b = view as? NSButton, let title = params["button"] as? String { return b.title == title ? b : nil }
                    if let b = view as? NSButton, b.keyEquivalent == chars, b.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == flags { return b }
                    return view.subviews.lazy.compactMap(button(in:)).first
                }
                let target = receiver?.contentView.flatMap(button(in:))
                target?.performClick(nil)
                let pressed = target?.title ?? "none"
                try await Task.sleep(for: .milliseconds(400))
                return ["pressed": pressed]
            }
            NSApp.postEvent(event, atStart: false)
            try await Task.sleep(for: .milliseconds(400))
            return describe(c.model)

        case "debug_paste_local" where AppController.withoutWindowsTest:
            let c = try target()
            let clipboard = NSPasteboard.withUniqueName()
            defer { clipboard.releaseGlobally() }
            clipboard.setString(params["text"] as? String ?? "", forType: .string)
            c.model.paste(from: clipboard, origin: .generic, in: c.window)
            try await waitForResult(c.model)
            return describe(c.model)

        case "debug_chat" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: the person writes a message in the agent panel.
            let c = try target()
            c.model.agentChat.personSays(params["text"] as? String ?? "")
            return ["ok": true]

        case "debug_state" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: what is being edited, a block or a note.
            let c = try target()
            return ["editing": c.model.editing.map { "\($0.side) row \($0.rowIndex)" } ?? "none",
                    "editing_note": c.model.editingNoteID ?? "none", "unlocked": c.model.editingUnlocked,
                    "paste_side": c.model.selectedPasteSide?.letter ?? "none",
                    "paste_field_focused": (c.window?.firstResponder as? PasteTargetView)?.isEngaged ?? false,
                    "free_caret": c.model.fullCaret.map { "\($0.side) \($0.line)" } ?? "none",
                    "free_current": c.model.fullCurrent ?? -1,
                    "mode": c.model.editMode.rawValue,
                    "unsaved_a": c.model.pending(.left), "unsaved_b": c.model.pending(.right),
                    "notes_unsaved": c.model.notesUnsaved, "free_draft": c.model.fullDraft != nil,
                    "window_edited": c.window?.isDocumentEdited ?? false, "window_title": c.window?.title ?? "",
                    "free_viewport": [c.model.freeScroll.viewport.offset, c.model.freeScroll.viewport.visible, c.model.freeScroll.viewport.content]]

        case "debug_free_scroll" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: a drag in the free editing minimap (point), or one editor scrolled
            // by the person (side and y, in points).
            let c = try target()
            if let point = params["point"] as? Double { c.model.freeScroll.scroll(toScale: point) }
            if let y = params["y"] as? Double { c.model.freeScroll.debugScroll((params["side"] as? String) == "right" ? .right : .left, y: y) }
            try await Task.sleep(for: .milliseconds(300))
            return ["tops": c.model.freeScroll.debugTops(), "viewport": [c.model.freeScroll.viewport.offset, c.model.freeScroll.viewport.visible]]

        case "debug_lock" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            let c = try target()
            c.model.toggleEditingLock()
            return ["unlocked": c.model.editingUnlocked]

        case "debug_action" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: a menu command such as undo: sent to what has the keyboard in the
            // window, which an app in the background doesn't do from the menu; focus (left or
            // right, with a line) first puts the caret in that side of free editing.
            let c = try target()
            if let side = params["focus"] as? String, let editor = c.model.freeScroll.editor(side == "right" ? .right : .left) as? NSTextView {
                c.window?.makeFirstResponder(editor)
                let lines = editor.string.split(separator: "\n", omittingEmptySubsequences: false).prefix(params["line"] as? Int ?? 0)
                let start = lines.reduce(0) { $0 + $1.utf16.count + 1 }
                editor.setSelectedRange(NSRange(location: min(start, editor.string.utf16.count), length: 0))
            }
            var handled = true
            if let action = params["action"] as? String {
                handled = (c.window?.firstResponder ?? c.window)?.tryToPerform(Selector((action)), with: nil) ?? false
            }
            try await Task.sleep(for: .milliseconds(300))
            let undo = c.window?.firstResponder?.undoManager
            return ["handled": handled, "first_responder": c.window?.firstResponder.map { String(describing: type(of: $0)) } ?? "none",
                    "can_undo": undo?.canUndo ?? false, "undo_name": undo?.undoActionName ?? "", "grouping": undo?.groupingLevel ?? -1,
                    "own_undo": undo === c.model.activeUndo]

        case "debug_click" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: a double click at a point of the window (from its top-left corner).
            // off_screen true leaves an agent's hidden window where it is, off the screen.
            let c = try target()
            guard let window = c.window, let x = params["x"] as? Double, let y = params["y"] as? Double else { throw AgentError("x and y are required.") }
            if params["off_screen"] as? Bool != true { window.makeKeyAndOrderFront(nil) }
            let point = NSPoint(x: x, y: window.frame.height - y)
            for count in 1...max(1, params["count"] as? Int ?? 2) {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    if let e = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                  windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: count, pressure: 1) {
                        if AppController.withoutWindowsTest {
                            // A hidden window does not dispatch its mouse-down to the field.
                            // Deliver to the actual hit-tested field only in this test mode.
                            if type == .leftMouseDown, c.recentsPanel == nil,
                               let field = window.contentView?.superview?.hitTest(point) as? PasteTargetView {
                                field.mouseDown(with: e)
                            } else {
                                window.sendEvent(e)
                            }
                        } else { NSApp.postEvent(e, atStart: false) }
                    }
                }
            }
            try await Task.sleep(for: .milliseconds(500))
            return ["editing": c.model.editing.map { "\($0.side) row \($0.rowIndex)" } ?? "none"]

        case "debug_edit" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            let c = try target()
            let side: Side = (params["side"] as? String) == "right" ? .right : .left
            if let text = params["commit"] as? String {
                c.model.finishEditing(text: text)
                try await waitForResult(c.model)
            } else {
                let row = params["row"] as? Int ?? 0
                guard row >= 0, row < (c.model.textComparison?.rows.count ?? 0) else { throw AgentError("row out of range") }
                c.model.beginEditing(side: side, rowIndex: row)
            }
            var out = describe(c.model)
            out["unsaved"] = c.model.isDirty
            return out

        case "debug_snapshot" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            let c = try target()
            if let window = c.window, params["width"] is Double || params["height"] is Double {
                var f = window.frame
                if let w = params["width"] as? Double { f.size.width = w }
                if let h = params["height"] as? Double { f.origin.y += f.size.height - h; f.size.height = h }
                window.setFrame(f, display: true)
            }
            try await Task.sleep(for: .milliseconds(600))
            guard let path = params["path"] as? String else { throw AgentError("path is required.") }
            // sheet: true photographs the sheet attached to the window (the save choice).
            let shot = params["modal"] as? Bool == true ? (NSApp.modalWindow ?? NSApp.windows.first { $0 is NSPanel && $0.isVisible })
                : (params["sheet"] as? Bool == true ? c.window?.attachedSheet : c.window)
            return ["ok": Screenshot.write(shot, to: URL(fileURLWithPath: path))]

        case "debug_tour" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: show_tour without bringing the window forward, so a comparison kept
            // out of sight can show a step to screenshot or debug_snapshot.
            let c = try target()
            let step = params["step"] as? Int ?? 1
            guard (0...Tour.steps.count).contains(step) else { throw AgentError("step must be from 0 to \(Tour.steps.count).") }
            c.model.tourStep = step == 0 ? nil : step - 1
            return ["step": step]

        case "close_comparison":
            let c = try target()
            // Unsaved edits are never dropped silently: the agent saves first, or says to discard.
            // The sample files' edits can't be saved, so they go with the window.
            if params["discard_edits"] as? Bool != true {
                if c.model.hasPendingEdits {
                    throw AgentError("This comparison has unsaved edits: call save first, or close_comparison with discard_edits true to drop them.")
                }
                // Notes live only in a saved comparison, and one being written isn't among them yet.
                if c.model.writingNote {
                    throw AgentError("The person is writing a note in this comparison: ask them before closing it, or pass discard_edits true to drop the note.")
                }
                if c.model.notesUnsaved {
                    throw AgentError("This comparison has notes that aren't saved: ask the person to save the comparison, or pass discard_edits true to drop them.")
                }
            }
            c.window?.close()
            return ["ok": true]

        case "debug_windows" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            return ["late_visible_fixes": DiffTableView.Coordinator.lateVisibleFixes,
                    "toolbars": NSApp.windows.compactMap { $0.toolbar?.items.map(\.itemIdentifier.rawValue).joined(separator: ",") },
                    "modal": NSApp.modalWindow.map { String(describing: type(of: $0)) } ?? "none",
                    "windows": NSApp.windows.map { "\(type(of: $0)) visible=\($0.isVisible) title=\($0.title)" }]

        case "debug_resize" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: resizes the comparison's window through the given widths, a step per
            // turn of the run loop as a live resize does, and says for each step how long it took,
            // which row was at the top and how many rows on screen were corrected after drawing.
            let c = try target()
            guard let window = c.window, let widths = params["widths"] as? [Double] else { throw AgentError("widths is required.") }
            func table(in view: NSView) -> NSTableView? {
                if let t = view as? NSTableView { return t }
                for sub in view.subviews { if let t = table(in: sub) { return t } }
                return nil
            }
            var steps: [[String: Any]] = []
            for w in widths {
                let before = DiffTableView.Coordinator.lateVisibleFixes
                let start = Date()
                var frame = window.frame
                frame.size.width = w
                window.setFrame(frame, display: true)
                window.displayIfNeeded()
                let ms = Date().timeIntervalSince(start) * 1000
                try await Task.sleep(for: .milliseconds(30))
                var top = -1
                if let t = table(in: window.contentView ?? NSView()), let clip = t.enclosingScrollView?.contentView {
                    top = t.row(at: NSPoint(x: 1, y: clip.bounds.minY + 0.5))
                }
                steps.append(["width": w, "ms": Int(ms), "top_row": top, "late_fixes": DiffTableView.Coordinator.lateVisibleFixes - before])
            }
            return ["steps": steps]

        case "debug_scroll" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: scrolls the text by `step` points `count` times, a step per turn of
            // the run loop as the wheel does, and says how long each step took to draw.
            let c = try target()
            guard let window = c.window else { throw AgentError("no window") }
            func table(in view: NSView) -> NSTableView? {
                if let t = view as? NSTableView { return t }
                for sub in view.subviews { if let t = table(in: sub) { return t } }
                return nil
            }
            guard let t = table(in: window.contentView ?? NSView()), let scroll = t.enclosingScrollView else { throw AgentError("no text") }
            let step = params["step"] as? Double ?? 40
            var times: [Int] = []
            let ahead = DiffTableView.Coordinator.prefetched, onScreen = DiffTableView.Coordinator.measuredOnScreen
            let rowLayouts = RowHost.layouts, skipped = RowHost.skipped
            // A copy out of sight is slowed down by App Nap: the steps would come far apart.
            let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "Scroll test")
            defer { ProcessInfo.processInfo.endActivity(activity) }
            for _ in 0..<(params["count"] as? Int ?? 30) {
                let start = Date()
                let y = scroll.contentView.bounds.minY + step
                scroll.contentView.setBoundsOrigin(NSPoint(x: 0, y: max(0, y)))
                scroll.reflectScrolledClipView(scroll.contentView)
                window.displayIfNeeded()
                times.append(Int(Date().timeIntervalSince(start) * 1000))
                try await Task.sleep(for: .milliseconds(16))
            }
            return ["ms": times,
                    "measured_ahead_before": ahead,
                    "measured_on_screen": DiffTableView.Coordinator.measuredOnScreen - onScreen,
                    "row_layouts": RowHost.layouts - rowLayouts,
                    "row_layouts_skipped": RowHost.skipped - skipped,
                    "rows_shown": t.rows(in: t.visibleRect).length]

        case "debug_scroll_log" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: start (on: true) or stop and read the scroll positions the lists went
            // through, to catch a jump that lasts one frame.
            if params["on"] as? Bool == true {
                DiffTableView.Coordinator.scrollLog = []
                DiffTableView.Coordinator.recordsScroll = true
                return ["ok": true]
            }
            DiffTableView.Coordinator.recordsScroll = false
            return ["positions": DiffTableView.Coordinator.scrollLog.map { Int($0.rounded()) },
                    "late_visible_fixes": DiffTableView.Coordinator.lateVisibleFixes]

        case "debug_about" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: opens the information panel and saves a picture of it.
            if AppController.withoutWindowsTest {
                let panel = AboutWindow.prepare()
                guard let screen = panel.screen else { throw AgentError("No screen.") }
                let area = screen.visibleFrame
                let offset = [panel.frame.midX - area.midX, panel.frame.midY - area.midY]
                if params["move"] as? Bool == true { panel.setFrameOrigin(area.origin) }
                return ["offset": offset, "visible": panel.isVisible]
            }
            AboutWindow.show()
            try await Task.sleep(for: .milliseconds(500))
            guard let path = params["path"] as? String else { throw AgentError("path is required.") }
            return ["ok": Screenshot.write(NSApp.windows.first { $0.title == L("About Difform") }, to: URL(fileURLWithPath: path))]

        case "debug_recents_panel" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            let c = try target()
            guard let window = c.window else { throw AgentError("No comparison window.") }
            if let show = params["show"] as? Bool, show != (c.recentsPanel != nil) {
                c.showRecents(nil)
                try await Task.sleep(for: .milliseconds(200))
            }
            window.contentView?.layoutSubtreeIfNeeded()
            let frame = c.recentsPanel.map { $0.convert($0.bounds, to: nil) } ?? .zero
            let size = c.recentsPanel?.bounds.size ?? NSHostingView(rootView: c.recentPairs(maxWidth: window.contentLayoutRect.width - 76)).fittingSize
            let hit = window.contentView?.superview?.hitTest(NSPoint(x: frame.midX, y: frame.midY))
            let inPanel = c.recentsPanel.map { panel in hit?.isDescendant(of: panel) == true } ?? false
            return ["width": size.width, "height": size.height, "shown": c.recentsPanel != nil,
                    "hits_panel": inPanel,
                    "center_x": frame.midX, "center_y": frame.midY,
                    "window_width": window.frame.width, "window_height": window.frame.height,
                    "toolbar_button": window.toolbar?.items.contains { $0.itemIdentifier == ToolbarDelegate.recentsID } ?? false]

        case "debug_drop_files" where AppController.withoutWindowsTest:
            // Exercise the real pane with Finder's multiple representations, without
            // touching the person's clipboard or sending mouse events to the desktop.
            let c = try target()
            guard let window = c.window as? ComparisonWindow, let paths = params["paths"] as? [String],
                  !paths.isEmpty else { throw AgentError("File paths required.") }
            let pane = params["side"] as? String == "right" ? window.rightDropRegion : window.leftDropRegion
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            let items = paths.map { path in
                let item = NSPasteboardItem()
                item.setString("Text representation", forType: .string)
                item.setString(URL(fileURLWithPath: path).absoluteString, forType: .fileURL)
                return item
            }
            guard board.writeObjects(items), pane?.receive(board) == true else { throw AgentError("Drop failed.") }
            try await waitForResult(c.model)
            return describe(c.model)

        case "debug_recents_menu" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: the titles of File › Recent comparisons, as the menu would show them.
            let menu = NSMenu()
            RecentsMenu.shared.menuNeedsUpdate(menu)
            return ["items": menu.items.map { $0.isSeparatorItem ? "---" : "\($0.title)\($0.isEnabled && $0.action != nil ? "" : " (off)")" }]

        case "debug_settings" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: opens Settings on a tab and saves a picture of the window.
            SettingsState.shared.tab = params["tab"] as? String ?? "general"
            AppController.shared.showSettings(nil)
            try await Task.sleep(for: .milliseconds(700))
            guard let path = params["path"] as? String else { throw AgentError("path is required.") }
            let w = NSApp.windows.first { $0.isVisible && $0.toolbar?.identifier == "DifformSettingsToolbar" } ?? NSApp.keyWindow
            return ["ok": Screenshot.write(w, to: URL(fileURLWithPath: path))]

        case "debug_replace" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: a file dropped on one side (left true or false).
            let c = try target()
            guard let path = params["path"] as? String else { throw AgentError("path is required.") }
            c.model.replace(params["left"] as? Bool == false ? .right : .left, with: URL(fileURLWithPath: path), in: c.window)
            try await waitForResult(c.model)
            return describe(c.model).merging(["left_dirty": c.model.leftDirty, "right_dirty": c.model.rightDirty]) { a, _ in a }

        case "debug_file_menu" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: the File menu (or the one named by `menu`, such as Difform) as it is
            // now, after validation.
            let title = params["menu"] as? String ?? L("File")
            guard let file = NSApp.mainMenu?.items.first(where: { $0.submenu?.title == title })?.submenu else { return ["items": []] }
            file.update()
            var out: [String: Any] = ["items": file.items.map { $0.isSeparatorItem ? "---" : "\($0.title) [\($0.action.map(NSStringFromSelector) ?? "-")] \($0.keyEquivalentModifierMask.contains(.shift) ? "⇧" : "")\($0.keyEquivalent)" }]
            if params["identifiers"] as? Bool == true {
                out["ids"] = file.items.map { "\($0.identifier?.rawValue ?? "-") <\($0.submenu?.items.map { $0.action.map(NSStringFromSelector) ?? "-" }.joined(separator: ",") ?? "")>" }
            }
            return out

        case "debug_quit" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: quits as Difform › Quit Difform does (AgentQuit, card Cesoie), and
            // says what is left once the answer has gone.
            RunLoop.main.perform { MainActor.assumeIsolated { NSApp.terminate(nil) } }
            return ["ok": true]

        case "debug_background" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: whether Difform is finishing an agent's work after the person quit.
            let work = AppController.shared.agentWork
            return ["finishing": AgentPresence.shared.finishingAfterQuit,
                    "dock_icon": NSApp.activationPolicy() == .regular, "hidden": NSApp.isHidden,
                    "hidden_comparisons": work.hiddenComparisons, "headless": work.headless, "chat": work.chatActive,
                    "connected": work.connected, "toast": ToastCenter.shared.current?.text ?? "none"]

        case "debug_close" where ProcessInfo.processInfo.environment["DIFFORM_DEBUG_KEYS"] != nil:
            // For tests only: closes as the window's close button does (with its questions).
            let c = try target()
            // From the run loop and not from the main queue, which would wait for the question's answer.
            RunLoop.main.perform { MainActor.assumeIsolated { c.window?.performClose(nil) } }
            return ["ok": true]

        default:
            throw AgentError("Unknown method \(method).")
        }
    }

    static func source(_ params: [String: Any], _ side: String) throws -> Source? {
        if let path = params["\(side)_path"] as? String, !path.isEmpty {
            let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
            guard FileManager.default.fileExists(atPath: url.path) else { throw AgentError("\(side)_path does not exist: \(path)") }
            return .file(url)
        }
        if let text = params["\(side)_text"] as? String {
            return .text(text, title: params["\(side)_title"] as? String ?? (side == "left" ? "A" : "B"))
        }
        return nil
    }

    static func waitForResult(_ model: ComparisonModel) async throws {
        for _ in 0..<600 {
            if !model.isLoading, !model.isSettling { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw AgentError("The comparison is still running.")
    }

    /// A comparison the agent just opened, kept as its work mode says (AgentWorkMode.opening):
    /// out of sight it is listed in the menu bar icon's menu, live it stays in front.
    static func adopt(_ c: ComparisonWindowController) {
        let presence = AgentPresence.shared
        if !presence.mode.showsNewWindows { presence.keepHidden(c) } else if presence.mode == .live { c.model.keepAgentLive() }
    }

    static func describe(_ m: ComparisonModel) -> [String: Any] {
        var out: [String: Any] = ["comparison_id": m.id, "title": m.title, "summary": m.subtitle]
        // Out of sight (headless mode) the window is off the screen.
        out["on_screen"] = !AgentPresence.shared.isHidden(m.id)
        out["left"] = m.left.map { $0.url?.path ?? $0.title } as Any
        out["right"] = m.right.map { $0.url?.path ?? $0.title } as Any
        if m.holdsPasted { out["pasted"] = [m.isPasted(.left) ? "left" : nil, m.isPasted(.right) ? "right" : nil].compactMap { $0 } }
        // While a comparison runs the window may still show the previous result for a moment
        // (LoadingPacing), but what the agent is told is that it is loading.
        if m.isLoading {
            out["kind"] = "loading"
            return out
        }
        switch m.state {
        case .text(let t):
            out["kind"] = "text"
            out["difference_count"] = t.changeCount
            out["lines_only_in_a"] = t.onlyInA
            out["lines_only_in_b"] = t.onlyInB
            out["changed_lines"] = t.changed
            out["changed_differences"] = t.changedDifferences
            out["current_difference"] = m.currentChange as Any
        case .folder(let f):
            out["kind"] = "folder"
            out["different"] = f.summary.different
            out["equal"] = f.summary.equal
            out["unmatched"] = f.summary.unmatched
        case .failed(let message):
            out["kind"] = "error"
            out["error"] = message
        case .partial(let left, let right):
            // One file (or both) couldn't be loaded; the other is still shown.
            out["kind"] = "error"
            let errors = [left.error, right.error].compactMap { $0.map(ComparisonModel.message(for:)) }
            out["error"] = errors.joined(separator: " ")
            if let e = left.error { out["left_error"] = ComparisonModel.message(for: e) }
            if let e = right.error { out["right_error"] = ComparisonModel.message(for: e) }
        case .loading:
            out["kind"] = "loading"
        case .empty:
            out["kind"] = "empty"
        }
        return out
    }

    static func folderResult(_ f: FolderComparison, filter: String?) -> [String: Any] {
        let items = f.flattened().filter { (item, _) in
            guard !item.isDirectory else { return false }
            switch filter {
            case "different": return item.status == .different || item.status == .kindMismatch
            case "unmatched": return item.status == .onlyLeft || item.status == .onlyRight
            case "equal": return item.status == .equal
            default: return item.status != .equal
            }
        }
        return ["left": f.leftURL.path, "right": f.rightURL.path, "summary": f.summaryDescription,
                "items": items.prefix(5000).map { ["path": $0.0.id, "status": $0.0.status.rawValue] }]
    }
}
