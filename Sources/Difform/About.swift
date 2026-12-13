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
/// it, its license, and the links to its page and to the author's photography portfolio. Shown by Difform › About Difform and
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

            // Line by line as the owner wrote it (his 1.12.0 round, 01). The links are the app's
            // buttons, with their hover, in the About window as in Settings, whose button style
            // drew them so and the window's did not.
            VStack(spacing: 4) {
                Text(L("✦ Utility made by Rocco 'Roccobot' Casadei, © 2026 ✦"))
                Text(L("License PolyForm Shield 1.0.0"))
                VStack(spacing: 6) {
                    link("roccobot.github.io/Difform", to: "https://roccobot.github.io/Difform/")
                    link("roccobot.me", to: "https://roccobot.me")
                }
                .padding(.top, 6)
            }
            .font(.system(size: 13))
            .padding(.top, 26)
            .padding(.bottom, 28)
        }
        .frame(width: 440)
        .foregroundStyle(Theme.text)
    }

    private func link(_ title: String, to address: String) -> some View {
        Link(destination: URL(string: address)!) {
            // 0.8 points higher, so it sits centered in the focus ring drawn around it.
            Text(title).foregroundStyle(Theme.accentText).offset(y: -0.8)
        }
        .buttonStyle(.app)
        .pointerStyle(.link)
    }
}

/// The About window: one, reused, with the panel and nothing else.
@MainActor
enum AboutWindow {
    private static var window: NSWindow?

    static func show() {
        let window = prepare()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    static func prepare() -> NSWindow {
        // A new view each time, so the icon's introduction plays at every opening (Bivio-01).
        let host = NSHostingController(rootView: AboutView().background(Theme.background))
        let panel: NSWindow
        if let window {
            panel = window
            panel.contentViewController = host
        } else {
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = L("About Difform")
            w.isReleasedWhenClosed = false
            w.backgroundColor = Theme.nsBackground
            window = w
            panel = w
        }
        // Hosting a fresh introduction can change the panel's size. Place the final
        // frame on the active screen even when the previous panel is still open.
        panel.setContentSize(host.view.fittingSize)
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.centerOnCurrentScreen()
        return panel
    }
}
