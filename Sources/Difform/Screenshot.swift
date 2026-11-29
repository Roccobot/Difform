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
                }
                if drawn == frames / 2, controller.model.changeCount > 1 {
                    controller.model.select(change: 1)
                }
                guard drawn >= frames else { return }
                timer.invalidate()
                let target = ProcessInfo.processInfo.environment["DIFFORM_DEMO_SETTINGS"] != nil ? AppController.shared.settingsWindowForChecks : controller.window
                let ok = write(target, to: url)
                exit(ok ? 0 : 1)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    static func write(_ window: NSWindow?, to url: URL) -> Bool {
        guard let window, let frameView = window.contentView?.superview else { return false }
        let bounds = frameView.bounds
        guard let rep = frameView.bitmapImageRepForCachingDisplay(in: bounds) else { return false }
        frameView.cacheDisplay(in: bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            return true
        } catch {
            FileHandle.standardError.write(Data("Could not write \(url.path): \(error)\n".utf8))
            return false
        }
    }
}
