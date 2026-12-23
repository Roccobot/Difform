import CryptoKit
import Foundation

/// The tools Difform offers to AI agents, in one place. The app serves this list (`list_tools`)
/// and runs the calls (`tool_call`); difform-mcp only relays both, so a new build of the app
/// shows its tools to an agent session that is already connected.
public enum ToolCatalog {
    static func schema(_ properties: [String: [String: Any]], required: [String] = []) -> [String: Any] {
        ["type": "object", "properties": properties, "required": required, "additionalProperties": false]
    }

    // JSON-shaped constants ([String: Any] is not Sendable): written once, only ever read.
    nonisolated(unsafe) static let idProp: [String: Any] = ["type": "string", "description": "comparison_id from open_comparison or list_comparisons. Omit for the frontmost window."]

    /// Name, description and input schema of every tool, as MCP's tools/list expects them.
    nonisolated(unsafe) public static let tools: [[String: Any]] = [
    ["name": "open_comparison",
     "description": "Open two files, two folders or two texts side by side in the Difform window, and return the comparison summary with its comparison_id. Give left_path/right_path for files or folders, or left_text/right_text for text you have in memory.",
     "inputSchema": schema([
        "left_path": ["type": "string", "description": "Absolute path of side A (file or folder)."],
        "right_path": ["type": "string", "description": "Absolute path of side B (file or folder)."],
        "left_text": ["type": "string", "description": "Text for side A, instead of a path."],
        "right_text": ["type": "string", "description": "Text for side B, instead of a path."],
        "left_title": ["type": "string"], "right_title": ["type": "string"],
        "label": ["type": "string", "description": "Window title."],
     ])],
    ["name": "list_comparisons",
     "description": "List the comparisons open in Difform with their ids and difference counts. A text comparison with a file that can't be loaded (deleted, moved, unreadable) has kind error and left_error or right_error, and still shows the other file on its half. While a comparison is being computed its kind is loading, even if the window still shows the previous result: the window waits a second before it shows the loading animation.",
     "inputSchema": schema([:])],
    ["name": "get_differences",
     "description": "Read the differences of a comparison. format 'structured' (default) lists each difference with its index, kind (change, only_in_a, only_in_b), line numbers and text of both sides, and how many of its lines are only in A, only in B and changed: in the standard mode a run of different lines is one difference, line by line each line is one. 'unified' returns a unified diff; 'summary' only the counts, in lines. For folders it lists the files that differ.",
     "inputSchema": schema([
        "comparison_id": idProp,
        "format": ["type": "string", "enum": ["structured", "unified", "summary"]],
        "context": ["type": "integer", "description": "Context lines for the unified format."],
        "max_lines_per_side": ["type": "integer"],
        "filter": ["type": "string", "enum": ["different", "unmatched", "equal", "all_changes"], "description": "Folders only."],
     ])],
    ["name": "go_to_difference",
     "description": "Scroll the window to a difference and select it (the person sees it highlighted, with your status message in the bottom bar).",
     "inputSchema": schema([
        "comparison_id": idProp,
        "index": ["type": "integer", "description": "0-based index from get_differences."],
        "message": ["type": "string", "description": "Short status shown to the person, e.g. 'checking the new loop'."],
     ], required: ["index"])],
    ["name": "go_to_line",
     "description": "Scroll the window to a line of side A (left) or B (right).",
     "inputSchema": schema([
        "comparison_id": idProp,
        "line": ["type": "integer", "description": "1-based line number."],
        "side": ["type": "string", "enum": ["left", "right"]],
     ], required: ["line"])],
    ["name": "add_note",
     "description": "Leave a note in the comparison window, shown right above a difference (or at the top when no difference is given). Use it to explain a change, flag a problem or answer the person inside the viewer. A row has one note at most on each side (A and B): adding a second one on the same side returns an error.",
     "inputSchema": schema([
        "comparison_id": idProp,
        "text": ["type": "string"],
        "difference_index": ["type": "integer", "description": "Difference the note belongs to."],
        "side": ["type": "string", "enum": ["left", "right"]],
        "line": ["type": "integer", "description": "A line instead of a difference index; the note attaches to the difference containing it."],
     ], required: ["text"])],
    ["name": "apply_difference",
     "description": "Resolve one difference in the window: copy_to_left puts B's version into A, copy_to_right puts A's into B, keep_both_left_first / keep_both_right_first put both versions on both sides. The files are not saved: the person reviews and saves with ⌘S, and can undo with ⌘Z. Works only when the person has opened the lock (editing) in the window.",
     "inputSchema": schema([
        "comparison_id": idProp,
        "index": ["type": "integer", "description": "0-based index from get_differences."],
        "action": ["type": "string", "enum": ["copy_to_left", "copy_to_right", "keep_both_left_first", "keep_both_right_first"]],
     ], required: ["index", "action"])],
    ["name": "list_notes", "description": "List the notes in a comparison: yours and the ones the person wrote (person true), with the lines they highlighted.", "inputSchema": schema(["comparison_id": idProp])],
    ["name": "remove_note", "description": "Remove one note.", "inputSchema": schema(["comparison_id": idProp, "note_id": ["type": "string"]], required: ["note_id"])],
    ["name": "clear_notes", "description": "Remove every note of a comparison.", "inputSchema": schema(["comparison_id": idProp])],
    ["name": "set_status",
     "description": "Show a short status message from you in the bottom bar of the window (empty text clears it).",
     "inputSchema": schema(["comparison_id": idProp, "text": ["type": "string"]], required: ["text"])],
    ["name": "swap_sides", "description": "Swap sides A and B.", "inputSchema": schema(["comparison_id": idProp])],
    ["name": "set_options",
     "description": "Change view options for all windows.",
     "inputSchema": schema([
        "ignore_whitespace": ["type": "boolean"],
        "view_mode": ["type": "string", "enum": ["side_by_side", "unified"]],
        "minimap": ["type": "string", "enum": ["left", "right", "hidden"]],
        "collapse_unchanged": ["type": "boolean"],
        "wrap_lines": ["type": "boolean"],
        "show_invisibles": ["type": "boolean"],
        "line_by_line": ["type": "boolean", "description": "Line-by-line comparison: every changed line is a difference of its own (three changed lines in a row count as three)."],
        "ab_assignment": ["type": "string", "enum": ["date", "name", "size"], "description": "Which of two files dropped together opens as A (left): the older one, the first by name, or the smaller one."],
        "multi_drop": ["type": "string", "enum": ["ignore", "first_two"], "description": "More than two files dropped: ignored with a notice, or the first two loaded."],
        "multi_drop_pick": ["type": "string", "enum": ["selection", "name", "date"], "description": "With first_two: which two (the Finder's order, alphabetical, the two modified most recently)."],
        "open_as_tabs": ["type": "boolean"],
        "open_pasted_in_free_editing": ["type": "boolean", "description": "A comparison with a pasted text on at least one side (paste_text) opens in free editing."],
        "wrap_around": ["type": "boolean", "description": "After the last difference, start again from the first."],
     ])],
    ["name": "paste_text",
     "description": "Paste a text on side A or B of a comparison's start screen (a window with an empty side), as the person does with ⌘V: Difform keeps it in a backup file until it is saved, and moves the backup to the Trash when the comparison closes. Without side, the text goes on the empty side (A when both are empty). Pasting on a side that already has something replaces it, with Undo for five seconds. When both sides are filled the comparison opens, in free editing if open_pasted_in_free_editing is on.",
     "inputSchema": schema(["comparison_id": idProp, "text": ["type": "string"], "side": ["type": "string", "enum": ["left", "right"]]], required: ["text"])],
    ["name": "replace_side",
     "description": "Load another file on one side of an open comparison, keeping the other side (as when the person drops a file on A or B). Refuses while that side has unsaved edits, unless discard_edits is true.",
     "inputSchema": schema(["comparison_id": idProp, "side": ["type": "string", "enum": ["left", "right"]],
                            "path": ["type": "string", "description": "Absolute path of the new file."],
                            "discard_edits": ["type": "boolean"]], required: ["side", "path"])],
    ["name": "list_recent_comparisons",
     "description": "The recent comparisons whose two items are still there, newest first (up to 10), as in File › Recent comparisons.",
     "inputSchema": schema([:])],
    ["name": "open_recent_comparison",
     "description": "Reopen a file pair, folder pair or saved package by its index in list_recent_comparisons, as in the Recents panel in the center of the window.",
     "inputSchema": schema(["index": ["type": "integer"]], required: ["index"])],
    ["name": "remove_recent_comparison",
     "description": "Remove one pair from the recent comparisons, by its index in list_recent_comparisons.",
     "inputSchema": schema(["index": ["type": "integer"]], required: ["index"])],
    ["name": "clear_recent_comparisons",
     "description": "Clear every recent comparison (File › Recent comparisons › Clear recents). Ask the person first.",
     "inputSchema": schema([:])],
    ["name": "load_test_files",
     "description": "Open Difform's two sample files (the ones of the tour), as File › Load test files does. They open as they ship and nothing about them is kept: save and save_comparison refuse them, and they never go in the recents.",
     "inputSchema": schema([:])],
    ["name": "check_file_associations",
     "description": "Which app opens .dre and .difform files; with fix true, makes Difform the one that opens them.",
     "inputSchema": schema(["fix": ["type": "boolean"]])],
    ["name": "set_edit_mode",
     "description": "Unlock or lock editing in the window: semi_manual lets apply_difference change the texts (the person sees each change and can undo it with ⌘Z); read_only locks them again.",
     "inputSchema": schema(["comparison_id": idProp, "mode": ["type": "string", "enum": ["read_only", "semi_manual"]]], required: ["mode"])],
    ["name": "save",
     "description": "Save the edited sides to their files: both (default), or only left (A) or right (B). In a .difform package edits wait for this call like in any document: it writes the copies inside the package and, saving both, its notes; each save is a step of the package's history.",
     "inputSchema": schema(["comparison_id": idProp, "side": ["type": "string", "enum": ["both", "left", "right"]]])],
    ["name": "start_session",
     "description": "Call this first whenever the person asks you to open or use Difform, in any words. Difform shows them a window where they choose which copy of Difform you work in (theirs, or a separate one started with a copy of their settings), the mode (normal, live or out of sight) and the integrated chat, on every time it opens. The chat, when on, continues this conversation. It returns their choice, already applied: with a separate copy every following tool works on that copy. If they cancel, ask them what they want instead. Pass what the person already said they want (for example 'out of sight in a separate copy'): it is selected in the window, the rest as they chose last time, and they confirm or change it. An older 'conversation' argument is accepted and ignored.",
     "inputSchema": schema([
        "copy": ["type": "string", "enum": ["same", "separate"], "description": "Their own copy, or a separate one."],
        "mode": ["type": "string", "enum": ["visible", "live", "headless"], "description": "Normal (visible), live, or out of sight (headless)."],
        "chat": ["type": "boolean", "description": "The integrated chat on or off."]])],
    ["name": "end_session",
     "description": "Call this as the last action when the person is done. It closes the MCP connection and releases the Difform session.",
     "inputSchema": schema([:])],
    ["name": "set_agent_mode",
     "description": "How you work with Difform, as the person chose (see the server instructions): headless keeps the comparisons you open in windows off the screen, which every tool and screenshot still reach, with an icon in the menu bar telling the person Difform is in use; live brings the window of each comparison you act on to the front, with 'An agent is at work: don't edit by hand.' in its bottom bar; visible, when you are done, puts any hidden comparison on the screen and removes the icon.",
     "inputSchema": schema(["mode": ["type": "string", "enum": ["headless", "live", "visible"]]], required: ["mode"])],
    ["name": "screenshot",
     "description": "A picture of a comparison's window, or of a Settings tab, as the person would see it, also out of sight in headless mode. You get the image; with path (absolute, .png added) it is also saved there.",
     "inputSchema": schema(["comparison_id": idProp, "target": ["type": "string", "enum": ["comparison", "settings"]],
                            "tab": ["type": "string", "enum": ["general", "theme", "text", "folders", "shortcuts", "integrations", "info"],
                                    "description": "The Settings tab (theme is Colors)."],
                            "path": ["type": "string", "description": "Absolute path of a PNG file to save as well."]])],
    ["name": "agent_mode",
     "description": "Open (on true) or close the chat panel at the side of the Difform window (opposite the minimap), so the person can give you instructions and read your answers there. message is shown as your first message. Opens an empty window if no comparison is open.",
     "inputSchema": schema(["comparison_id": idProp, "on": ["type": "boolean"], "message": ["type": "string"]], required: ["on"])],
    ["name": "wait_for_message",
     "description": "In agent mode: wait (up to timeout_seconds, at most 45) for the person to write in Difform's chat panel and return their messages. Empty messages means nothing yet: call it again. agent_mode false means they closed the panel: stop.",
     "inputSchema": schema(["comparison_id": idProp, "timeout_seconds": ["type": "number"]])],
    ["name": "send_message",
     "description": "In agent mode: show your answer in Difform's chat panel.",
     "inputSchema": schema(["comparison_id": idProp, "text": ["type": "string"]], required: ["text"])],
    ["name": "save_comparison",
     "description": "Save the comparison to a file: format reference (default) writes a .dre with references to the two files (it finds them after a move or rename); format package writes a .difform package with a copy of both files and a history of every save, edited from then on instead of the originals. Notes are kept only in a package.",
     "inputSchema": schema(["comparison_id": idProp, "path": ["type": "string", "description": "Absolute path; the extension is added."],
                            "format": ["type": "string", "enum": ["reference", "package"]]], required: ["path"])],
    ["name": "open_saved_comparison",
     "description": "Open a saved comparison (.dre or .difform; .dif, the older extension, opens too). For a .dre whose file is gone, it says which, so you can tell the person.",
     "inputSchema": schema(["path": ["type": "string"]], required: ["path"])],
    ["name": "export_files",
     "description": "For a comparison opened from a .difform package: copy its two files to a folder.",
     "inputSchema": schema(["comparison_id": idProp, "folder": ["type": "string", "description": "Absolute path of the folder."]], required: ["folder"])],
    ["name": "set_appearance",
     "description": "Switch Difform's theme at once: light, dark, or system (follow macOS).",
     "inputSchema": schema(["theme": ["type": "string", "enum": ["light", "dark", "system"]]], required: ["theme"])],
    ["name": "set_language",
     "description": "Switch Difform's interface language at once: english, italian, or system (the language of macOS).",
     "inputSchema": schema(["language": ["type": "string", "enum": ["english", "italian", "system"]]], required: ["language"])],
    ["name": "show_tour",
     "description": "Show Difform's short tour (five steps over the window, each lighting one part) in a comparison, from the first step or a given one (1-5); step 0 closes it.",
     "inputSchema": schema(["comparison_id": idProp, "step": ["type": "integer", "minimum": 0, "maximum": 5]])],
    ["name": "reload_comparison",
     "description": "Load a comparison's files again, as Try again does in the window: a file that was missing and is back where it was comes back. Unsaved edits stay as they are.",
     "inputSchema": schema(["comparison_id": idProp])],
    ["name": "check_for_updates",
     "description": "Check for a new version of Difform (the download edition, with Sparkle): Sparkle's window shows the person the outcome, and they choose whether to install. Difform also checks once a day on its own, if they agreed.",
     "inputSchema": schema([:])],
    ["name": "close_comparison",
     "description": "Close a comparison window. It refuses with unsaved edits (save first), with notes not saved in a comparison file, or while the person is writing a note; pass discard_edits true to drop them all.",
     "inputSchema": schema(["comparison_id": idProp, "discard_edits": ["type": "boolean"]])],
]

    /// The app method that runs each tool.
    static let methodForTool: [String: String] = [
    "open_comparison": "open_comparison", "list_comparisons": "list_comparisons", "get_differences": "get_differences",
    "go_to_difference": "go_to_difference", "go_to_line": "go_to_line", "add_note": "add_note", "list_notes": "list_notes",
    "remove_note": "remove_note", "clear_notes": "clear_notes", "set_status": "set_status", "swap_sides": "swap_sides",
    "set_options": "set_options", "close_comparison": "close_comparison", "apply_difference": "apply_difference",
    "set_edit_mode": "set_edit_mode", "save": "save", "set_agent_mode": "set_agent_mode", "start_session": "start_session", "end_session": "end_session", "screenshot": "screenshot",
    "set_appearance": "set_appearance", "set_language": "set_language", "show_tour": "show_tour",
    "replace_side": "replace_side", "paste_text": "paste_text", "list_recent_comparisons": "list_recent_comparisons",
    "open_recent_comparison": "open_recent_comparison", "remove_recent_comparison": "remove_recent_comparison", "clear_recent_comparisons": "clear_recent_comparisons",
    "load_test_files": "load_test_files", "check_file_associations": "check_file_associations",
    "reload_comparison": "reload_comparison", "check_for_updates": "check_for_updates",
    "save_comparison": "save_comparison", "open_saved_comparison": "open_saved_comparison", "export_files": "export_files",
    "agent_mode": "agent_mode", "wait_for_message": "wait_for_message", "send_message": "send_message",
]

    /// What the server tells the agent when it connects: what Difform is, every tool by group,
    /// and how to work with the person. A test checks that every tool of the list is named here.
    public static let instructions = """
    Difform is a diff viewer the person is looking at: everything you do shows in its window.

    Tools:
    - Saved comparisons: save_comparison (references .dre, or a .difform package with copies and \
    history), open_saved_comparison, export_files (a package's two files to a folder), \
    check_file_associations (which app opens them).
    - Comparisons: open_comparison (two files, two folders or two texts), list_comparisons, \
    get_differences (structured, unified or summary), swap_sides, replace_side (another file on \
    one side), paste_text (a text on A or B of the start screen, as the person pastes it), \
    reload_comparison (the files again, as Try again), close_comparison, \
    load_test_files (the tour's sample files, which open as they ship and can't be saved). A file \
    that can't be loaded leaves the other on its \
    half: list_comparisons says which side and why (left_error, right_error).
    - Recent comparisons (the Recents panel in the center of the window): list_recent_comparisons, open_recent_comparison, \
    remove_recent_comparison, \
    clear_recent_comparisons.
    - Moving the view: go_to_difference, go_to_line.
    - Talking in the window: add_note, list_notes, remove_note, clear_notes (notes above a \
    difference, one at most on each side of a row; the person writes notes too, and a .difform \
    package keeps them all), set_status \
    (a short line in the bottom bar).
    - View options: set_options (ignore whitespace, line-by-line comparison, side by side or \
    unified, minimap, collapsed lines, wrapping, invisible characters, which file \
    opens as A, more than two files dropped, tabs, wrap around, pasted texts in free editing), \
    set_appearance (light, dark or system theme), set_language (english, italian or system), \
    show_tour (the five-step tour of the window, for a person new to Difform).
    - The app: check_for_updates (a new version, shown in Sparkle's window).
    - Changing files: set_edit_mode (read_only or semi_manual), apply_difference (copy one side's \
    version to the other, or keep both), save (both sides, or only left or right).
    - Working with the person: start_session (their choice of copy, mode and chat, first of all), \
    set_agent_mode (headless, live or visible), screenshot (a picture of \
    a comparison or of a Settings tab, which you see, also out of sight), agent_mode (a chat panel \
    in Difform), wait_for_message and send_message (read and answer in that panel).

    When the person asks you to open or use Difform, in any words, call start_session first: \
    Difform shows them a window to choose the copy (theirs or a separate one), the mode and the \
    integrated chat, and applies the choice before it returns. Don't ask them these questions \
    yourself.
    Normal mode: what you open shows like the person's own windows.
    Out of sight (headless): your comparisons open in windows off the screen; every tool works on \
    them, and screenshot shows you what they look like. The person can bring one forward from the \
    menu bar icon, which switches to live mode.
    Live mode: each comparison you act on comes to the front, and its bottom bar asks the person \
    not to edit by hand.
    When you are done, call set_agent_mode with visible: hidden comparisons come on the screen and \
    the icon goes away. Then call end_session as your last action so the helper process exits.
    When the person quits Difform while you work out of sight or in the chat, Difform stays only \
    to let you finish, for at most 15 minutes, then quits (with the chat at work it asks the \
    person first). Once it has quit, a tool doesn't start it again: the call answers that the \
    person quit it. Ask them whether to open it, and call start_session only if they want it.
    Difform knows you are connected while this connector runs: when it ends, or is silent for \
    10 seconds, Difform closes the chat panel, goes back to normal mode with your hidden \
    comparisons on the screen, and tells the person that the agent disconnected; with nobody \
    connected, quitting Difform is immediate. A Difform you started and the person never used \
    then quits on its own after 30 seconds.
    The chat, when on, continues this conversation: the panel already greets the person in your \
    name, so don't greet them again: start listening at once. What the person writes in the panel \
    reaches you as <channel source="difform"> messages when this session was started with \
    claude --dangerously-load-development-channels server:difform, otherwise only while you loop \
    on wait_for_message; answer with send_message.
    To change files: set_edit_mode semi_manual, apply_difference for each difference, then save.
    To test Difform without touching the person's own copy, start a second one with \
    DIFFORM_INSTANCE=<name> (open -n): it keeps its own settings, recent comparisons and \
    connection, and a connector or difform command started with the same variable works with it.
    """

    /// The app method for a tool, or nil when no tool has that name.
    public static func method(forTool name: String) -> String? { methodForTool[name] }

    /// A fingerprint of the list: it changes exactly when a tool, its description or its
    /// schema changes, so an agent is told to reload the list only then.
    public static let revision: String = {
        let data = (try? JSONSerialization.data(withJSONObject: tools, options: [.sortedKeys])) ?? Data()
        return SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
    }()
}
