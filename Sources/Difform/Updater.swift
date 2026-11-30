#if !APPSTORE
import AppKit
import DifformCore
import Sparkle

/// Automatic updates of the full version with Sparkle 2, from the appcast named by `SUFeedURL` in
/// Info.plist. Not in the Mac App Store edition, where the Store updates the app (Package.swift,
/// DIFFORM_APPSTORE).
///
/// Sparkle's standard behavior is kept: on the second launch it asks once whether to check
/// automatically (`SUEnableAutomaticChecks` is left out on purpose, so the question is asked), then
/// checks once a day. An update is accepted only if its zip carries a valid EdDSA signature for
/// `SUPublicEDKey`, besides the Developer ID signature that macOS checks.
///
/// The updater stays off when `UpdatePolicy` says so: in a test instance (`DIFFORM_DEBUG_KEYS`,
/// the screenshot mode), which must not talk to the feed or write Sparkle's settings in Rocco's
/// defaults, and in a build with no feed or no valid public key.
@MainActor
final class Updater {
    static let shared = Updater()

    private var controller: SPUStandardUpdaterController?

    /// Why the updater did not start, or `nil` once it runs.
    private(set) var reasonNotStarted: String? = "not started yet"

    private init() {}

    /// Called once, when launching is over.
    func start(testInstance: Bool) {
        guard controller == nil else { return }
        let info = Bundle.main.infoDictionary ?? [:]
        reasonNotStarted = UpdatePolicy.reasonNotToStart(feedURL: info["SUFeedURL"] as? String,
                                                         publicEDKey: info["SUPublicEDKey"] as? String,
                                                         testInstance: testInstance)
        guard reasonNotStarted == nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }

    /// False while a check or an update is under way, and when the updater does not run.
    var canCheckForUpdates: Bool { controller?.updater.canCheckForUpdates ?? false }

    /// Check for Updates: Sparkle's own window shows the outcome, even when Difform is up to date.
    func checkForUpdates(_ sender: Any?) { controller?.checkForUpdates(sender) }
}

extension AppController {
    @objc func checkForUpdates(_ sender: Any?) { Updater.shared.checkForUpdates(sender) }
}
#endif
