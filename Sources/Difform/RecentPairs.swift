import AppKit
import DifformCore
import SwiftUI

/// The last pairs compared (files or folders), newest first. A pair is shown only while both
/// items still exist, with the same name, in the same place, and of the same kind. A comparison
/// saved as a package (.difform) is one entry for the package, shown by its name with the two
/// files under it (Recenti-01, the owner's 1.6.2 round, K); a reference (.dre) is not listed, as
/// its two files already are.
@MainActor
final class RecentPairs: ObservableObject {
    static let shared = RecentPairs()
    /// Between the two file names in small text (a package's row, the menu): the plain
    /// two-headed arrow, in its text form, reads better small than ⇄ (the owner's 1.7.0 screen test).
    static let arrow = "\u{2194}\u{FE0E}"
    private let key = "recentPairs2"
    private let kept = 12
    static let shown = 3

    struct Pair: Equatable, Identifiable {
        var left: String
        var right: String
        var isFolder: Bool
        var date: Date?
        /// Bookmarks of both sides (security-scoped in the App Store edition).
        var leftBookmark: Data? = nil
        var rightBookmark: Data? = nil
        /// The package the two files are the copies of, when the pair is a saved package.
        var package: String? = nil
        var packageBookmark: Data? = nil
        var id: String { package ?? (left + "\n" + right) }
        var leftURL: URL { URL(fileURLWithPath: left) }
        var rightURL: URL { URL(fileURLWithPath: right) }
        var packageURL: URL? { package.map { URL(fileURLWithPath: $0) } }
        /// A package's name, as the person gave it.
        var title: String? { packageURL?.deletingPathExtension().lastPathComponent }
        static func == (a: Pair, b: Pair) -> Bool { a.package == b.package && a.left == b.left && a.right == b.right }

        /// The same two items, in either order.
        func matches(_ a: URL?, _ b: URL?) -> Bool {
            guard let a, let b else { return false }
            let x = a.standardizedFileURL.path, y = b.standardizedFileURL.path
            return (x == left && y == right) || (x == right && y == left)
        }
    }

    @Published private(set) var pairs: [Pair] = []

    private init() {
        let d = AppDefaults.store
        if let stored = d.array(forKey: key) as? [[String: Any]] {
            pairs = stored.compactMap { e in
                guard let l = e["left"] as? String, let r = e["right"] as? String else { return nil }
                var pair = Pair(left: l, right: r, isFolder: e["folder"] as? Bool ?? false,
                                date: (e["date"] as? Double).map(Date.init(timeIntervalSince1970:)),
                                leftBookmark: e["leftBookmark"] as? Data, rightBookmark: e["rightBookmark"] as? Data,
                                package: e["package"] as? String, packageBookmark: e["packageBookmark"] as? Data)
                // A package's copies saved by 1.6 without the package are the package now.
                if pair.package == nil, let p = PackageComparison.package(containing: pair.leftURL) { pair.package = p.standardizedFileURL.path }
                if let bookmark = pair.packageBookmark {
                    var stale = false
                    if let url = try? URL(resolvingBookmarkData: bookmark, options: Edition.resolveOptions, relativeTo: nil, bookmarkDataIsStale: &stale) {
                        Edition.access(url)
                        pair.package = url.standardizedFileURL.path
                    }
                }
                // In the sandbox a path alone opens nothing: the bookmark gives the access back
                // (and follows a file that was moved since).
                for (bookmark, isLeft) in [(pair.leftBookmark, true), (pair.rightBookmark, false)] {
                    guard let bookmark else { continue }
                    var stale = false
                    if let url = try? URL(resolvingBookmarkData: bookmark, options: Edition.resolveOptions, relativeTo: nil, bookmarkDataIsStale: &stale) {
                        Edition.access(url)
                        if isLeft { pair.left = url.standardizedFileURL.path } else { pair.right = url.standardizedFileURL.path }
                    }
                }
                return pair
            }
            // A pair of the sample files recorded before 1.11.0 goes (the owner's 1.10.0 notes, A).
            .filter { !SampleFiles.involves($0.leftURL, $0.rightURL, in: AppController.samplesFolder) }
        } else if let old = d.array(forKey: "recentPairs") as? [[String]] {
            pairs = old.compactMap { $0.count == 2 ? Pair(left: $0[0], right: $0[1], isFolder: false, date: nil) : nil }
        }
    }

    /// The most pairs listed in File › Recent comparisons.
    static let inMenu = 10

    func record(left: URL, right: URL, isFolder: Bool) {
        // The sample files are never listed (the owner's 1.10.0 notes, A).
        guard !SampleFiles.involves(left, right, in: AppController.samplesFolder) else { return }
        let package = isFolder ? nil : PackageComparison.package(containing: left)
        let pair = Pair(left: left.standardizedFileURL.path, right: right.standardizedFileURL.path, isFolder: isFolder, date: Date(),
                        leftBookmark: try? left.bookmarkData(options: Edition.bookmarkOptions, includingResourceValuesForKeys: nil, relativeTo: nil),
                        rightBookmark: try? right.bookmarkData(options: Edition.bookmarkOptions, includingResourceValuesForKeys: nil, relativeTo: nil),
                        package: package?.standardizedFileURL.path,
                        packageBookmark: try? package?.bookmarkData(options: Edition.bookmarkOptions, includingResourceValuesForKeys: nil, relativeTo: nil))
        pairs.removeAll { $0 == pair }
        pairs.insert(pair, at: 0)
        if pairs.count > kept { pairs.removeLast(pairs.count - kept) }
        save()
    }

    /// Right click › Remove from recents, in the toolbar popover.
    func remove(_ pair: Pair) {
        pairs.removeAll { $0 == pair }
        save()
    }

    /// File › Recent comparisons › Clear recents.
    func clear() {
        pairs.removeAll()
        save()
    }

    private func save() {
        AppDefaults.store.set(pairs.map { p -> [String: Any] in
            var e: [String: Any] = ["left": p.left, "right": p.right, "folder": p.isFolder]
            if let d = p.date { e["date"] = d.timeIntervalSince1970 }
            if let b = p.leftBookmark { e["leftBookmark"] = b }
            if let b = p.rightBookmark { e["rightBookmark"] = b }
            if let pkg = p.package { e["package"] = pkg }
            if let b = p.packageBookmark { e["packageBookmark"] = b }
            return e
        }, forKey: key)
    }

    /// The pairs whose two items are still there, newest first: three in the centered panel
    /// and up to ten in the File menu.
    var available: [Pair] { available(limit: Self.shown) }

    func available(limit: Int) -> [Pair] {
        let fm = FileManager.default
        // A file in the Trash is gone for the person, even though it is still on the disk (the
        // owner's 1.13.0 request).
        func ok(_ path: String, folder: Bool) -> Bool {
            var dir: ObjCBool = false
            return !PastedTexts.isInTrash(path) && fm.fileExists(atPath: path, isDirectory: &dir) && dir.boolValue == folder
        }
        return Array(pairs.filter { ($0.package.map { !PastedTexts.isInTrash($0) && fm.fileExists(atPath: $0) } ?? true) && ok($0.left, folder: $0.isFolder) && ok($0.right, folder: $0.isFolder) }.prefix(limit))
    }

    /// Opens a recent pair (a package with its notes), or brings it forward when it is already
    /// open; `into` is the empty comparison of the start screen it was chosen on, if any.
    static func open(_ pair: Pair, into model: ComparisonModel? = nil) {
        let app = AppController.shared
        if let other = app.controllers.first(where: { $0.model !== model && pair.matches($0.model.left?.url, $0.model.right?.url) }) {
            other.window?.makeKeyAndOrderFront(nil)
            ToastCenter.shared.show(L("This pair of files or folders is already open"), symbol: "macwindow.on.rectangle")
            return
        }
        let here = model.flatMap { m in app.controllers.first { $0.model === m } }
        if let url = pair.packageURL {
            app.openSaved(url, into: here)?.window?.makeKeyAndOrderFront(nil)
        } else if let model {
            model.setSides(left: .file(pair.leftURL), right: .file(pair.rightURL))
        } else {
            _ = app.openComparison(left: .file(pair.leftURL), right: .file(pair.rightURL))
        }
    }
}

/// Recent pairs in the centered panel. Rows keep a common centre axis as names grow.
struct RecentPairsView: View {
    @ObservedObject private var recents = RecentPairs.shared
    var maxWidth: CGFloat
    let open: (RecentPairs.Pair) -> Void
    let clear: () -> Void

    static func width(for pairs: [RecentPairs.Pair], limitedTo limit: CGFloat) -> CGFloat {
        let nameFont = NSFont.systemFont(ofSize: 13, weight: .semibold)
        let folderFont = NSFont.systemFont(ofSize: 11)
        func width(_ text: String, font: NSFont) -> CGFloat {
            (text as NSString).size(withAttributes: [.font: font]).width
        }
        let centre = pairs.map { pair in
            let names = [pair.leftURL.lastPathComponent, pair.rightURL.lastPathComponent]
            if let title = pair.title {
                let subtitle = names.joined(separator: "  \(RecentPairs.arrow)  ")
                return max(width(title, font: nameFont), width(subtitle, font: folderFont)) + 8
            }
            let folders = [pair.leftURL, pair.rightURL].map { $0.deletingLastPathComponent().lastPathComponent }
            let namesWidth = names.map { width($0, font: nameFont) }.max() ?? 0
            let foldersWidth = folders.map { width($0, font: folderFont) }.max() ?? 0
            return (max(namesWidth, foldersWidth) + 8) * 2 + RecentPairRow.arrowColumn
        }.max() ?? 0
        let sideColumns = 2 * (RecentPairRow.sideColumn + 10)
        return min(limit, max(340, ceil(centre + sideColumns + 16)))
    }

    var body: some View {
        let pairs = recents.available
        VStack(spacing: 6) {
            Text(L("Recent comparisons"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .padding(.vertical, 4)
            if pairs.isEmpty {
                Text(L("No recent comparisons"))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.bottom, 10)
            } else {
                ForEach(pairs) { pair in
                    Group {
                        if pair.package != nil {
                            RecentPackageRow(pair: pair) { open(pair) }
                        } else {
                            RecentPairRow(pair: pair) { open(pair) }
                        }
                    }
                    .contextMenu {
                        Button(L("Remove from recents")) { recents.remove(pair) }
                        Button(L("Remove all recents"), action: clear)
                    }
                }
            }
        }
        .padding(8)
        .frame(width: Self.width(for: pairs, limitedTo: maxWidth))
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.outline.opacity(0.45), lineWidth: 0.5)
                .allowsHitTesting(false)
        }
    }
}

/// One pair as a list row. The two names take equal halves around the compare arrows, and
/// the columns at the sides have fixed widths, so the arrows line up on every row.
struct RecentPairRow: View {
    let pair: RecentPairs.Pair
    let action: () -> Void
    @State private var hovering = false
    @ObservedObject private var prefs = Prefs.shared
    private var colors: (fill: Color, hover: Color, edge: Color, ink: Color) {
        Theme.recentColors(palette: prefs.diffPalette)
    }

    static let sideColumn: CGFloat = 92
    static let arrowColumn: CGFloat = 34

    private var when: String {
        guard let date = pair.date else { return "" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: Localization.code)
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: Date())
    }

    private func folder(_ url: URL) -> String {
        let parent = url.deletingLastPathComponent()
        return parent.path == FileManager.default.homeDirectoryForCurrentUser.path ? "~" : parent.lastPathComponent
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                Image(systemName: pair.isFolder ? "folder" : "doc.on.doc")
                    .font(.system(size: 17))
                    .foregroundStyle(colors.ink)
                    .frame(width: Self.sideColumn, alignment: .center)
                    // The same margin as the date column on the right, so ⇄ sits at the row's center.
                    .padding(.leading, 10)
                VStack(spacing: 2) {
                    HStack(spacing: 0) {
                        name(pair.leftURL.lastPathComponent).frame(maxWidth: .infinity, alignment: .trailing)
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(colors.ink)
                            .frame(width: Self.arrowColumn)
                            .accessibilityLabel(L("compared with"))
                        name(pair.rightURL.lastPathComponent).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    HStack(spacing: 0) {
                        place(folder(pair.leftURL)).frame(maxWidth: .infinity, alignment: .trailing)
                        Color.clear.frame(width: Self.arrowColumn, height: 1)
                        place(folder(pair.rightURL)).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                HStack(spacing: 6) {
                    Text(when).font(.system(size: 11)).foregroundStyle(Theme.secondaryText).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.secondaryText)
                }
                .frame(width: Self.sideColumn, alignment: .trailing)
                .padding(.trailing, 10)
            }
            .padding(.vertical, 7)
            // The accent edge runs the full height and follows the card's rounded corners.
            .background(
                HStack(spacing: 0) {
                    colors.edge.frame(width: 3)
                    hovering ? colors.hover : colors.fill
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .tip(LF("Open %@ and %@", pair.left, pair.right))
    }

    /// A long name loses its middle, so the end and the extension stay readable.
    private func name(_ s: String) -> some View {
        Text(s).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
            .lineLimit(1).truncationMode(.middle).padding(.horizontal, 4)
    }

    private func place(_ s: String) -> some View {
        Text(s).font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
            .lineLimit(1).truncationMode(.middle).padding(.horizontal, 4)
    }
}

/// A saved package as a list row (Recenti-01): its name at the center, the two files smaller under
/// it, with the same side columns as a pair, so the rows line up.
struct RecentPackageRow: View {
    let pair: RecentPairs.Pair
    let action: () -> Void
    @State private var hovering = false
    @ObservedObject private var prefs = Prefs.shared
    private var colors: (fill: Color, hover: Color, edge: Color, ink: Color) {
        Theme.recentColors(palette: prefs.diffPalette)
    }

    private var when: String {
        guard let date = pair.date else { return "" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: Localization.code)
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: Date())
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                Image(systemName: "shippingbox")
                    .font(.system(size: 17))
                    .foregroundStyle(colors.ink)
                    .frame(width: RecentPairRow.sideColumn, alignment: .center)
                    .padding(.leading, 10)
                VStack(spacing: 2) {
                    Text(pair.title ?? "")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
                        .lineLimit(1).truncationMode(.middle)
                    Text("\(pair.leftURL.lastPathComponent)  \(RecentPairs.arrow)  \(pair.rightURL.lastPathComponent)")
                        .font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
                        .lineLimit(1).truncationMode(.middle)
                }
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity)
                HStack(spacing: 6) {
                    Text(when).font(.system(size: 11)).foregroundStyle(Theme.secondaryText).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.secondaryText)
                }
                .frame(width: RecentPairRow.sideColumn, alignment: .trailing)
                .padding(.trailing, 10)
            }
            .padding(.vertical, 7)
            .background(
                HStack(spacing: 0) {
                    colors.edge.frame(width: 3)
                    hovering ? colors.hover : colors.fill
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .tip(LF("Open %@", pair.package ?? ""))
    }
}

/// A minimal floppy disk, drawn in one color: saves one side.
struct DiskShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let s = min(r.width, r.height)
        let o = CGPoint(x: r.midX - s / 2, y: r.midY - s / 2)
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * s, y: o.y + y * s) }
        // Body with the top-right corner cut.
        p.move(to: pt(0.12, 0.08))
        p.addLine(to: pt(0.72, 0.08))
        p.addLine(to: pt(0.92, 0.28))
        p.addLine(to: pt(0.92, 0.92))
        p.addLine(to: pt(0.08, 0.92))
        p.addLine(to: pt(0.08, 0.12))
        p.closeSubpath()
        // Shutter and label.
        p.addRect(CGRect(origin: pt(0.28, 0.08), size: CGSize(width: 0.36 * s, height: 0.24 * s)))
        p.addRect(CGRect(origin: pt(0.24, 0.56), size: CGSize(width: 0.52 * s, height: 0.30 * s)))
        return p
    }
}

struct SaveSideButton: View {
    let side: Side
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            DiskShape()
                .stroke(Theme.secondaryText, style: StrokeStyle(lineWidth: 1.1, lineJoin: .round))
                .frame(width: 12, height: 12)
                .padding(3)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tip(side == .left ? L("Save A only") : L("Save B only"))
    }
}
