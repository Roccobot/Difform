import AppKit
import SwiftUI

/// Keyboard shortcuts in running text, each in its own small rounded box (like inline code, in
/// the system font): write them between backticks, as in "swap them with `⌘\`".
enum KeyCaps {
    /// A shortcut drawn as a box, sized for text of `fontSize`; it draws itself each time it is
    /// shown, so its colors follow the light or dark theme.
    static func image(_ key: String, fontSize: CGFloat) -> NSImage {
        let font = NSFont.systemFont(ofSize: fontSize - 2, weight: .medium)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
        let textSize = (key as NSString).size(withAttributes: attributes)
        // No taller than the line, so a box never pushes its line apart from the others.
        let size = NSSize(width: ceil(textSize.width) + 8, height: ceil(fontSize * 1.1))
        let image = NSImage(size: size, flipped: false) { rect in
            let box = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 4, yRadius: 4)
            Theme.nsKeyCapFill.setFill()
            box.fill()
            Theme.nsKeyCapEdge.setStroke()
            box.lineWidth = 1
            box.stroke()
            let origin = NSPoint(x: (rect.width - textSize.width) / 2, y: (rect.height - textSize.height) / 2)
            (key as NSString).draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.labelColor])
            return true
        }
        image.accessibilityDescription = key
        return image
    }

    /// How far a symbol rises from the line's baseline, in points, where its own placement does not
    /// sit on the middle of the text: the two locks of the tour's third step, raised by 2.2 pixels
    /// on a Retina screen as the owner measured them (2026-11-30). The pencil and the key boxes are
    /// right as they are.
    private static let symbolRise: [String: CGFloat] = ["lock.fill": 1.1, "lock.open.fill": 1.1]

    /// Two pieces of text one after the other (the interpolation that replaces `+` on `Text`,
    /// deprecated in macOS 26; a format of two placeholders that no string table translates).
    private static func joined(_ a: Text, _ b: Text) -> Text { Text("\(a)\(b)") }

    /// Plain text in which every {name} is the SF Symbol of that name.
    private static func symbols(_ string: String) -> Text {
        var result = Text(verbatim: "")
        var rest = Substring(string)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            result = joined(result, Text(rest[..<open]))
            let name = String(rest[rest.index(after: open)..<close])
            result = joined(result, Text(Image(systemName: name)).baselineOffset(symbolRise[name] ?? 0))
            rest = rest[rest.index(after: close)...]
        }
        return joined(result, Text(rest))
    }

    /// The text with every `key` turned into a box, or only set in bold (`boxed` false: a box
    /// makes its line taller than the others, which a paragraph with a fixed line height, like
    /// the tour's, hides).
    static func text(_ string: String, fontSize: CGFloat = NSFont.preferredFont(forTextStyle: .callout).pointSize, boxed: Bool = true) -> Text {
        var result = Text(verbatim: "")
        for (i, part) in string.components(separatedBy: "`").enumerated() where !part.isEmpty {
            if i % 2 == 1 {
                result = joined(result, boxed ? Text(Image(nsImage: image(part, fontSize: fontSize))).baselineOffset(-fontSize * 0.2)
                                              : Text(part).bold())
            } else {
                result = joined(result, symbols(part))
            }
        }
        return result
    }
}
