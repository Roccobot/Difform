import AppKit

/// Finder items can advertise both file URLs and the contents of a text file.
/// Read the original pasteboard before any conversion to a string.
public enum ComparisonInput: Equatable {
    case files([URL])
    case text(String)

    @MainActor public static func files(in board: NSPasteboard) -> [URL] {
        board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    @MainActor public init?(from board: NSPasteboard) {
        let urls = Self.files(in: board)
        if !urls.isEmpty {
            self = .files(urls)
        } else if board.availableType(from: [.fileURL]) == nil, let string = board.string(forType: .string) {
            self = .text(string)
        } else {
            return nil
        }
    }
}
