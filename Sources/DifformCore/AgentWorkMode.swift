import Foundation

/// How an agent connected through the MCP connector works with Difform (the full version only).
/// The agent asks the person at the start which one they want, and sets it with set_agent_mode.
/// Author: Rocco Casadei, a.k.a. Roccobot
public enum AgentWorkMode: String, CaseIterable, Sendable {
    /// No choice made, or the agent is done: what it opens shows like the person's own windows.
    case visible
    /// Out of sight: the agent's comparisons are windows kept off the screen, which every tool and
    /// screenshot still reach; an icon in the menu bar and a mark in the person's windows say that
    /// Difform is in use, and from the icon the person brings one forward and goes live.
    case headless
    /// Live: every action brings the agent's window to the front, so the person sees each step.
    case live

    /// Whether a comparison the agent opens goes on the screen.
    public var showsNewWindows: Bool { self != .headless }

    /// Whether each action brings the agent's window to the front.
    public var bringsWindowForward: Bool { self == .live }

    /// Whether the menu bar icon and the windows' mark say that an agent works out of sight.
    public var showsIndicator: Bool { self == .headless }

    /// How a comparison the agent opens goes on the screen, the same for every tool that opens one
    /// (open_comparison, open_saved_comparison, load_test_files): out of sight it stays off the
    /// screen; live it comes to the front; otherwise it shows like the person's own windows, in
    /// front unless the agent asked not to (`activate` false).
    public func opening(activateRequested: Bool = true) -> (onScreen: Bool, activate: Bool) {
        switch self {
        case .headless: (false, false)
        case .live: (true, true)
        case .visible: (true, activateRequested)
        }
    }

    /// The windows still off the screen when the mode changes to this one: out of sight they stay
    /// hidden, otherwise they all come on screen.
    public func windowsToShow(hidden: [String]) -> [String] { self == .headless ? [] : hidden }
}
