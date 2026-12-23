import Foundation

/// Which edition this build is. The Mac App Store edition (`make appstore`, compiled with
/// `-D APPSTORE`) runs in the App Sandbox and leaves out what the sandbox doesn't allow: the
/// agent connector (MCP) and its local server, the command line tool and
/// Git setup. Files the person opens are reached through security-scoped bookmarks, so recent
/// pairs and saved references still open after a restart.
enum Edition {
    #if APPSTORE
    static let isAppStore = true
    #else
    static let isAppStore = false
    #endif

    /// Bookmark options: security-scoped in the sandbox, plain elsewhere.
    static var bookmarkOptions: URL.BookmarkCreationOptions { isAppStore ? [.withSecurityScope] : [] }
    /// Without mounting: reading the recent pairs must not connect to a network disk that is away.
    static var resolveOptions: URL.BookmarkResolutionOptions { isAppStore ? [.withSecurityScope, .withoutUI, .withoutMounting] : [.withoutUI, .withoutMounting] }

    /// Opens the sandbox's door to a file or folder reached through a bookmark, for as long as
    /// the app runs (outside the sandbox there is no door to open).
    static func access(_ url: URL) {
        if isAppStore { _ = url.startAccessingSecurityScopedResource() }
    }
}
