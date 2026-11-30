import AppKit

@MainActor
enum Screenshot {
    /// Lets the window draw `frames` frames (about 60 per second), selects the second
    /// difference so the picture shows navigation, then writes a PNG and quits.
    static func capture(controller: ComparisonWindowController, to url: URL, frames: Int) {
        var drawn = 0
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { timer in
            MainActor.assumeIsolated {
                drawn += 1
                controller.window?.displayIfNeeded()
                if drawn == 10, ProcessInfo.processInfo.environment["DIFFORM_DEMO_SETTINGS"] != nil {
                    AppController.shared.showSettings(nil)
                    // Active, so the chosen tab and the window's buttons are drawn in color, as the
                    // owner sees them (an inactive window draws the chosen tab blank).
                    NSApp.activate()
                    AppController.shared.settingsWindowForChecks?.makeKeyAndOrderFront(nil)
                }
                if drawn == frames / 2, controller.model.changeCount > 1 {
                    controller.model.select(change: 1)
                }
                guard drawn >= frames else { return }
                timer.invalidate()
                // DIFFORM_DEMO_HOLD leaves the windows on screen, for screencapture, which draws the
                // Liquid Glass of the settings' tab bar that the window's own drawing leaves blank;
                // Tools/store-screenshots.sh photographs them and quits the app.
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_HOLD"] != nil { return }
                let target = ProcessInfo.processInfo.environment["DIFFORM_DEMO_SETTINGS"] != nil ? AppController.shared.settingsWindowForChecks : controller.window
                let ok = write(target, to: url)
                exit(ok ? 0 : 1)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    /// The window as drawn, with the sheet attached to it, if any, over the window dimmed as macOS
    /// dims it (a sheet is a window of its own, which the window's own drawing leaves out).
    static func write(_ window: NSWindow?, to url: URL) -> Bool {
        guard let data = pngData(window) else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            return true
        } catch {
            FileHandle.standardError.write(Data("Could not write \(url.path): \(error)\n".utf8))
            return false
        }
    }

    /// The window as a PNG, also off the screen (the agent's screenshot tool).
    static func pngData(_ window: NSWindow?) -> Data? {
        guard let window, let frameView = window.contentView?.superview else { return nil }
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        let bounds = frameView.bounds
        guard let rep = frameView.bitmapImageRepForCachingDisplay(in: bounds) else { return nil }
        frameView.cacheDisplay(in: bounds, to: rep)
        if let sheet = window.attachedSheet, let sheetView = sheet.contentView?.superview,
           let sheetRep = sheetView.bitmapImageRepForCachingDisplay(in: sheetView.bounds) {
            sheetView.cacheDisplay(in: sheetView.bounds, to: sheetRep)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSColor.black.withAlphaComponent(window.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? 0.35 : 0.2).setFill()
            bounds.fill(using: .sourceAtop)
            let origin = NSPoint(x: sheet.frame.minX - window.frame.minX, y: sheet.frame.minY - window.frame.minY)
            let place = NSRect(origin: origin, size: sheetView.bounds.size)
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
            shadow.shadowBlurRadius = 24
            shadow.shadowOffset = NSSize(width: 0, height: -6)
            shadow.set()
            NSBezierPath(roundedRect: place, xRadius: 16, yRadius: 16).addClip()
            sheetRep.draw(in: place)
            NSGraphicsContext.restoreGraphicsState()
        }
        return rep.representation(using: .png, properties: [:])
    }
}
