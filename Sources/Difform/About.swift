import AppKit
import SwiftUI

/// What Difform is built with. It uses no third-party library: only Apple's frameworks and
/// two published diff algorithms, implemented in DifformCore.
enum Credits {
    struct Item: Identifiable {
        let name: String
        let license: String
        var id: String { name }
    }

    static var items: [Item] {
        [
            Item(name: "SwiftUI, AppKit, Combine", license: "Apple"),
            Item(name: "Network, CryptoKit, ImageIO", license: "Apple"),
            Item(name: "Uniform Type Identifiers", license: "Apple"),
            Item(name: "SF Symbols", license: "Apple"),
            Item(name: "Swift Standard Library", license: "Apache-2.0"),
            Item(name: L("Myers' diff algorithm (1986)"), license: L("Published method")),
            Item(name: L("Patience diff (Bram Cohen)"), license: L("Published method")),
        ]
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    /// The copyright and license line, from the bundle's `NSHumanReadableCopyright`, so the panel
    /// and the Finder's Get Info say the same.
    static var copyright: String? {
        Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String
    }

    /// The app icon in its standard look (the default, light rendition), as Icon Composer draws it.
    static var icon: NSImage {
        if let url = Bundle.main.url(forResource: "AboutIcon", withExtension: "png"), let image = NSImage(contentsOf: url) { return image }
        return NSApp.applicationIconImage
    }

    /// The layers of the icon's introduction (IconIntro), placed like `icon`; `nil` outside the
    /// app bundle.
    static func introLayers() -> IntroLayers? {
        func image(_ name: String) -> NSImage? {
            Bundle.main.url(forResource: "intro-\(name)", withExtension: "png").flatMap(NSImage.init(contentsOf:))
        }
        guard let base = image("base"), let shapes = image("shapes") else { return nil }
        let shadows = ["line1", "curve", "line2"].compactMap { image("shadow-\($0)") }
        guard shadows.count == 3 else { return nil }
        return IntroLayers(base: base, shapes: shapes, shadows: shadows)
    }
}

/// The information panel: icon, name and version, the libraries and resources used, who made
/// it, the link to the author's photography portfolio, and the copyright and license. Shown by Difform › About Difform and
/// in Settings › Info.
struct AboutView: View {
    var body: some View {
        VStack(spacing: 0) {
            IconIntro(size: 112)
                .padding(.top, 28)
            Text("Difform")
                .font(.system(size: 26, weight: .semibold))
                .padding(.top, 14)
            Text(LF("Version %@", Credits.version))
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryText)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 6) {
                Text(L("Libraries and resources"))
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.bottom, 4)
                ForEach(Credits.items) { item in
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.name)
                        Spacer(minLength: 16)
                        Text(item.license).foregroundStyle(Theme.secondaryText)
                    }
                    .font(.system(size: 13))
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 26)

            VStack(spacing: 4) {
                Text(L("App made by Rocco 'Roccobot' Casadei, 2026"))
                    .font(.system(size: 13))
                Link(destination: URL(string: "https://roccobot.me")!) {
                    // 0.8 points higher, so it sits centered in the focus ring drawn around it.
                    Text("roccobot.me").foregroundStyle(Theme.accentText).offset(y: -0.8)
                }
                .font(.system(size: 13))
                .pointerStyle(.link)
                // Under the link (the owner's 1.11.0 round, 07).
                if let copyright = Credits.copyright {
                    Text(copyright)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.top, 6)
                }
            }
            .padding(.top, 26)
            .padding(.bottom, 28)
        }
        .frame(width: 440)
        .foregroundStyle(Theme.text)
    }
}

/// The About window: one, reused, with the panel and nothing else.
@MainActor
enum AboutWindow {
    private static var window: NSWindow?

    static func show() {
        // A new view each time, so the icon's introduction plays at every opening (Bivio-01).
        let host = NSHostingController(rootView: AboutView().background(Theme.background))
        if let window {
            window.contentViewController = host
        } else {
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = L("About Difform")
            w.isReleasedWhenClosed = false
            w.backgroundColor = Theme.nsBackground
            window = w
        }
        if window?.isVisible == false { window?.centerOnCurrentScreen() }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}
