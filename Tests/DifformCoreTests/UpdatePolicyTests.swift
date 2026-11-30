import Foundation
import Testing
@testable import DifformCore

/// Campanella: the full version updates itself with Sparkle, and only a build that can verify an
/// update (an HTTPS feed and a real EdDSA public key) outside a test instance starts the updater.
@Suite("Update policy")
struct UpdatePolicyTests {
    private let key = Data(repeating: 7, count: 32).base64EncodedString()

    @Test func aReleaseBuildStarts() {
        #expect(UpdatePolicy.reasonNotToStart(feedURL: UpdatePolicy.feedURL, publicEDKey: key, testInstance: false) == nil)
    }

    @Test func aTestInstanceNeverTalksToTheFeed() {
        #expect(UpdatePolicy.reasonNotToStart(feedURL: UpdatePolicy.feedURL, publicEDKey: key, testInstance: true) != nil)
    }

    @Test func noHTTPSFeedOrNoKeyStaysOff() {
        #expect(UpdatePolicy.reasonNotToStart(feedURL: nil, publicEDKey: key, testInstance: false) != nil)
        #expect(UpdatePolicy.reasonNotToStart(feedURL: "http://roccobot.github.io/Difform/appcast.xml", publicEDKey: key, testInstance: false) != nil)
        #expect(UpdatePolicy.reasonNotToStart(feedURL: UpdatePolicy.feedURL, publicEDKey: nil, testInstance: false) != nil)
        #expect(UpdatePolicy.reasonNotToStart(feedURL: UpdatePolicy.feedURL, publicEDKey: "not a key", testInstance: false) != nil)
    }

    /// The feed in Info.plist is the one the policy names, so the site and the app agree.
    @Test func infoPlistNamesTheFeed() throws {
        let plist = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Resources/Info.plist")
        let info = try #require(NSDictionary(contentsOf: plist))
        #expect(info["SUFeedURL"] as? String == UpdatePolicy.feedURL)
    }
}
