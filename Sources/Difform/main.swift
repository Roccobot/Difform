import AppKit
import SwiftUI

/// Sample texts for the first look and for `--screenshot` (original placeholder copy).
enum DemoContent {
    static let left = """
    Notes on the harbour lighthouse
    The lamp turns once every twelve seconds and can be seen from the far side of the bay.
    Fishing boats leave before dawn and come back when the tide turns.
    The keeper writes the weather in a blue notebook every morning.
    In winter the path to the tower is closed after dark.
    Visitors may climb the stairs on Saturdays between ten and four.
    The old fog horn was removed in the spring and taken to the museum.
    There are 112 steps from the door to the gallery.
    From the top you can count the islands on a clear day.
    """

    static let right = """
    Notes on the harbour lighthouse
    The lamp turns once every ten seconds and can be seen from the far side of the bay.
    Fishing boats leave before dawn and come back when the tide turns.
    The keeper records the weather in a green notebook every morning and every evening.
    Visitors may climb the stairs on Saturdays and Sundays between ten and four.
    There are 112 steps from the door to the gallery.
    From the top you can count the islands on a clear day.
    A small café opened next to the tower this summer.
    """
}

@MainActor
func launch() {
    let arguments = CommandLine.arguments
    var screenshotPath: String? = nil
    var launchedByAgent = false
    var loadingGIFFolder: String? = nil
    var introWebFolder: String? = nil
    var chooserPreviewFolder: String? = nil
    var fileArguments: [String] = []
    var index = 1
    while index < arguments.count {
        let arg = arguments[index]
        if arg == "--loading-gif", index + 1 < arguments.count {
            loadingGIFFolder = arguments[index + 1]
            index += 2
            continue
        }
        if arg == "--intro-web", index + 1 < arguments.count {
            introWebFolder = arguments[index + 1]
            index += 2
            continue
        }
        if arg == "--chooser-preview", index + 1 < arguments.count {
            chooserPreviewFolder = arguments[index + 1]
            index += 2
            continue
        }
        if arg == "--launched-by-agent" {
            launchedByAgent = true
            index += 1
            continue
        }
        if arg == "--screenshot", index + 1 < arguments.count {
            screenshotPath = arguments[index + 1]
            index += 2
            continue
        }
        if arg.hasPrefix("-NS") || arg.hasPrefix("-Apple") || arg.hasPrefix("-psn_") {
            index += arg.hasPrefix("-psn_") ? 1 : 2
            continue
        }
        if !arg.hasPrefix("-") { fileArguments.append(arg) }
        index += 1
    }

    // Register the existing process-local AutoFill preference before AppKit initializes.
    UserDefaults.standard.register(defaults: ["NSAutoFillHeuristicControllerEnabled": false])
    let app = NSApplication.shared
    if let loadingGIFFolder {
        LoadingRecorder.write(to: URL(fileURLWithPath: loadingGIFFolder))
        exit(0)
    }
    if let introWebFolder {
        IntroWebRecorder.write(to: URL(fileURLWithPath: introWebFolder))
        exit(0)
    }
    if let chooserPreviewFolder {
        ChooserPreview.write(to: URL(fileURLWithPath: chooserPreviewFolder))
        exit(0)
    }
    let controller = AppController.shared
    controller.launchedByAgent = launchedByAgent
    app.delegate = controller

    if let screenshotPath {
        // Draw without taking focus from what the person is doing, save the window, quit.
        controller.screenshotMode = true
        app.setActivationPolicy(.accessory)
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                Prefs.shared.applyAppearance()
                let left: Source, right: Source
                if fileArguments.count >= 2 {
                    left = .file(URL(fileURLWithPath: fileArguments[0]))
                    right = .file(URL(fileURLWithPath: fileArguments[1]))
                } else {
                    left = .text(DemoContent.left, title: "lighthouse-notes-v1.txt")
                    right = .text(DemoContent.right, title: "lighthouse-notes-v2.txt")
                }
                let empty = ProcessInfo.processInfo.environment["DIFFORM_DEMO_EMPTY"] != nil
                let c = controller.openComparison(left: empty ? nil : left, right: empty ? nil : right, activate: false)
                // 1280 by 800 points: 2560 by 1600 pixels on a Retina screen, a size the Mac App Store takes.
                c.window?.setFrame(NSRect(x: 80, y: 80, width: 1280, height: 800), display: true)
                c.window?.orderFrontRegardless()
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_NOTE"] != nil {
                    c.model.agentActivity = AgentActivity(author: "Claude Code", message: "is looking at difference 2")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        c.model.addNote(AgentNote(id: "demo", changeIndex: 1, side: nil, line: nil, text: "The keeper now writes twice a day: check that the schedule section agrees.", author: "Claude Code"))
                        c.model.agentFocus = 1
                    }
                }
                // DIFFORM_DEMO_EDIT shows the block editor open on the second difference, side A (the
                // one the screenshot selects, so the view keeps its first lines in sight).
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_EDIT"] != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        c.model.setEditMode(.limited)
                        if let row = c.model.rowIndex(ofChange: 1) { c.model.beginEditing(side: .left, rowIndex: row) }
                    }
                }
                // DIFFORM_DEMO_FREE shows both files whole in free editing.
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_FREE"] != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { c.model.setEditMode(.free) }
                }
                // DIFFORM_DEMO_TOUR=n shows step n of the first launch's tour.
                if let step = ProcessInfo.processInfo.environment["DIFFORM_DEMO_TOUR"].flatMap(Int.init), step > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { c.model.tourStep = step - 1 }
                }
                // DIFFORM_DEMO_SAVE shows the sheet that explains the two ways to save a comparison.
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_SAVE"] != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { c.saveComparison(nil) }
                }
                // DIFFORM_DEMO_SAVECARDS draws the cards of the "save the changes?" alert instead.
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_SAVECARDS"] != nil {
                    let cards = SaveOneSideCards(left: URL(fileURLWithPath: "/Users/demo/Documenti/relazione-trimestrale-bozza.md"), leftTitle: "A",
                                                 right: URL(fileURLWithPath: "/Users/demo/Documenti/relazione-trimestrale.md"), rightTitle: "B") { _ in }
                        .padding(20).background(Theme.background)
                    let renderer = ImageRenderer(content: cards)
                    renderer.scale = 2
                    if let image = renderer.nsImage, let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: screenshotPath))
                    }
                    exit(0)
                }
                // DIFFORM_DEMO_CHAT opens the side chat on the empty (or demo) comparison, so a
                // screenshot can show the greeting and the chat's edge in the title bar.
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_CHAT"] != nil {
                    c.model.agentChat.open(agent: "Claude Code")
                    c.model.agentChat.agentSays(LF("%@ is connected", "Claude Code"))
                }
                if ProcessInfo.processInfo.environment["DIFFORM_DEMO_TOAST"] != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        // DIFFORM_DEMO_TOAST=language checks the language toast (it changes the
                        // saved language: the check puts it back afterwards).
                        if ProcessInfo.processInfo.environment["DIFFORM_DEMO_TOAST"] == "language" {
                            AppController.shared.switchLanguage(nil)
                        } else {
                            ToastCenter.shared.show(L("macOS theme"), symbol: "circle.lefthalf.filled")
                        }
                    }
                }
                Screenshot.capture(controller: c, to: URL(fileURLWithPath: screenshotPath), frames: 120)
            }
        }
    } else {
        app.setActivationPolicy(.regular)
        if !fileArguments.isEmpty {
            let urls = fileArguments.map { URL(fileURLWithPath: $0) }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { controller.application(app, open: urls) }
            }
        }
    }

    app.run()
}

MainActor.assumeIsolated { launch() }
