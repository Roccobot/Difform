import AppKit
import SwiftUI

/// The app's push button: a filled rounded rectangle with an outline that reads on both themes, text
/// in the main text color, a step darker (light theme) or lighter (dark theme) under the
/// pointer and one more step while pressed. Glass alone almost vanishes on a flat background.
struct AppButtonStyle: ButtonStyle {
    /// Smaller, for the status bar.
    var compact = false
    /// Chosen with the keyboard (Tab on the tour's card): a ring in the accent says so.
    var focused = false
    /// As large as a large prominent button beside it (Cancel next to Close).
    var large = false
    /// As wide as the space it has (the two answers above the closing question's card).
    var wide = false
    func makeBody(configuration: Configuration) -> some View {
        AppButton(configuration: configuration, compact: compact, focused: focused, large: large, wide: wide)
    }
}

private struct AppButton: View {
    let configuration: ButtonStyle.Configuration
    var compact = false
    var focused = false
    var large = false
    var wide = false
    @State private var hovering = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var enabled

    private var fill: Color {
        if configuration.isPressed { return Theme.buttonPressed }
        return hovering && enabled ? Theme.buttonHover : Theme.buttonFill
    }

    var body: some View {
        configuration.label
            .font(.system(size: compact ? 12 : large ? 15 : 13, weight: .medium))
            .foregroundStyle(enabled ? Theme.text : Theme.secondaryText)
            // A wide button takes the width it is given, so it has no minimum: two of them side by
            // side at 200 points each (plus padding) overflowed the sheet that closes with notes
            // (the owner's 1.7.0 screen test). Its title stays on one line, and the row gives the
            // longer one more room (the owner's 1.10.0 notes, B: Save the files only went on two).
            .lineLimit(1)
            .fixedSize(horizontal: wide, vertical: false)
            .frame(minWidth: large && !wide ? 200 : nil, maxWidth: wide ? .infinity : nil)
            .padding(.horizontal, compact ? 10 : large ? 20 : 12)
            .padding(.vertical, compact ? 2 : large ? 9 : 5)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fill)
                    RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.buttonStroke, lineWidth: 1)
                }
                .shadow(color: .black.opacity(colorScheme == .light ? 0.07 : 0), radius: 1.5, y: 1)
            }
            .overlay {
                if focused { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.accent, lineWidth: 2).padding(-3) }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(enabled ? 1 : 0.6)
            // Only the color change is animated: an animation tied to hovering would also move the button
            // when it changes place under the pointer (the tour's card, when it moves to the next step).
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
    }
}

/// A small icon button with no border that shows a rounded highlight under the pointer.
struct HoverIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverIcon(configuration: configuration)
    }
}

private struct HoverIcon: View {
    let configuration: ButtonStyle.Configuration
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        configuration.label
            .foregroundStyle(enabled ? Theme.text : Theme.secondaryText.opacity(0.5))
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.16 : (hovering && enabled ? 0.09 : 0)))
            )
            .contentShape(Rectangle())
            // Only the color change is animated: an animation tied to hovering would also move the button
            // when it changes place under the pointer (the tour's card, when it moves to the next step).
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
    }
}

extension ButtonStyle where Self == AppButtonStyle {
    static var app: AppButtonStyle { AppButtonStyle() }
}

extension ButtonStyle where Self == HoverIconButtonStyle {
    static var hoverIcon: HoverIconButtonStyle { HoverIconButtonStyle() }
}

/// A rounded veil under the pointer, for buttons that keep their own look.
struct HoverHighlight: ViewModifier {
    var cornerRadius: CGFloat = 4
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.primary.opacity(hovering && enabled ? 0.10 : 0))
                    .allowsHitTesting(false)
            )
            // Only the color change is animated: an animation tied to hovering would also move the button
            // when it changes place under the pointer (the tour's card, when it moves to the next step).
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
    }
}

extension View {
    func hoverHighlight(cornerRadius: CGFloat = 4) -> some View { modifier(HoverHighlight(cornerRadius: cornerRadius)) }
}

/// The main button of a choice (Apply): filled with a color, its text white or near black,
/// whichever reads better on that fill in the current theme (WCAG contrast).
struct ProminentButtonStyle: ButtonStyle {
    let tint: Color
    var compact = false
    /// The one answer a sheet is about, wide and taller (Close in the closing question).
    var large = false
    var wide = false
    func makeBody(configuration: Configuration) -> some View {
        ProminentButton(configuration: configuration, tint: tint, compact: compact, large: large, wide: wide)
    }
}

private struct ProminentButton: View {
    let configuration: ButtonStyle.Configuration
    let tint: Color
    var compact = false
    var large = false
    var wide = false
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    @Environment(\.self) private var environment

    /// White or near black, whichever contrasts more with the fill as SwiftUI resolves it in
    /// this view's theme.
    private var label: Color {
        let nearBlack = Color(red: 0.10, green: 0.11, blue: 0.11)   // #1A1C1B
        // On the accent (#43B59E), by the owner's choice: white in the light theme, near black in
        // the dark one.
        if tint == Theme.accent { return environment.colorScheme == .light ? .white : nearBlack }
        let c = tint.resolve(in: environment)
        let y = 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
        let onWhite = 1.05 / (y + 0.05), onDark = (y + 0.05) / (0.0105 + 0.05)
        return onWhite >= onDark ? .white : nearBlack
    }

    var body: some View {
        configuration.label
            .font(.system(size: compact ? 12 : large ? 15 : 13, weight: .semibold))
            .foregroundStyle(label)
            // A wide button takes the width it is given, so it has no minimum: two of them side by
            // side at 200 points each (plus padding) overflowed the sheet that closes with notes
            // (the owner's 1.7.0 screen test). Its title stays on one line, and the row gives the
            // longer one more room (the owner's 1.10.0 notes, B: Save the files only went on two).
            .lineLimit(1)
            .fixedSize(horizontal: wide, vertical: false)
            .frame(minWidth: large && !wide ? 200 : nil, maxWidth: wide ? .infinity : nil)
            .padding(.horizontal, compact ? 10 : large ? 20 : 12)
            .padding(.vertical, compact ? 2 : large ? 9 : 5)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(configuration.isPressed ? 0.18 : (hovering ? 0.09 : 0))))
            .opacity(enabled ? 1 : 0.5)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            // Only the color change is animated: an animation tied to hovering would also move the button
            // when it changes place under the pointer (the tour's card, when it moves to the next step).
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
    }
}

/// Two cards in the "save the changes?" alert, one per side: the badge, the file's name and its
/// folder, on the palette's recent-comparison colors. A click saves only that side.
struct SaveOneSideCards: View {
    let left: URL?
    let leftTitle: String
    let right: URL?
    let rightTitle: String
    let choose: (Side) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Or save only one side:"))
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondaryText)
            SaveSideCard(letter: "A", url: left, title: leftTitle) { choose(.left) }
            SaveSideCard(letter: "B", url: right, title: rightTitle) { choose(.right) }
        }
        .padding(.vertical, 2)
        .frame(width: 300, alignment: .leading)
    }
}

private struct SaveSideCard: View {
    let letter: String
    let url: URL?
    let title: String
    let action: () -> Void
    @State private var hovering = false
    @ObservedObject private var prefs = Prefs.shared
    @Environment(\.colorScheme) private var colorScheme

    private var folder: String? {
        guard let url else { return nil }
        let parent = url.deletingLastPathComponent()
        return parent.path == FileManager.default.homeDirectoryForCurrentUser.path ? "~" : parent.lastPathComponent
    }

    var body: some View {
        let colors = Theme.recentColors(palette: prefs.diffPalette)
        Button(action: action) {
            HStack(spacing: 10) {
                SideBadge(side: letter == "A" ? .left : .right, fontSize: 11, size: 20, behind: colors.fill)
                VStack(alignment: .leading, spacing: 1) {
                    Text(LF("Save only %@", letter))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                    Text(url?.lastPathComponent ?? title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1).truncationMode(.middle)
                    if let folder {
                        HStack(spacing: 3) {
                            Image(systemName: "folder").font(.system(size: 9))
                            Text(folder).lineLimit(1).truncationMode(.middle)
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.secondaryText)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(colors.ink)
            }
            .padding(.vertical, 7)
            .padding(.leading, 11)
            .padding(.trailing, 10)
            .background(
                HStack(spacing: 0) {
                    colors.edge.frame(width: 3)
                    hovering ? colors.hover : colors.fill
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(url?.path ?? title)
    }
}
