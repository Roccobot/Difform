// Prints the number of the first on-screen window of an app (by its name) whose title is the given
// one, for screencapture -l. Used by Tools/store-screenshots.sh for the Finder scene.
// Author: Rocco Casadei, a.k.a. Roccobot
import CoreGraphics

let owner = CommandLine.arguments[1], title = CommandLine.arguments[2]
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
if let w = list.first(where: { ($0[kCGWindowOwnerName as String] as? String) == owner && ($0[kCGWindowName as String] as? String) == title
                              && ($0[kCGWindowLayer as String] as? Int) == 0 }) {
    print(w[kCGWindowNumber as String]!)
}
