// swift-tools-version:6.2
import PackageDescription

// Sparkle 2 (automatic updates of the full version, downloaded from GitHub) is the official binary
// package: a signed Sparkle.framework, plus the tools to make and sign updates in
// .build/artifacts/sparkle/Sparkle/bin. `make` embeds the framework in Contents/Frameworks, where
// the rpath points. The Mac App Store edition (`make appstore`, in its own build folder) links no
// Sparkle, which the Store does not allow: the Makefile sets DIFFORM_APPSTORE=1 for that build.
// The package stays a dependency either way, so Package.resolved is the same for both.
let appStore = Context.environment["DIFFORM_APPSTORE"] == "1"

var appDependencies: [Target.Dependency] = ["DifformCore"]
if !appStore { appDependencies.append(.product(name: "Sparkle", package: "Sparkle")) }

let package = Package(
    name: "Difform",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Difform", targets: ["Difform"]),
        .executable(name: "difform-cli", targets: ["DifformCLI"]),
        .executable(name: "difform-mcp", targets: ["DifformMCP"]),
        .library(name: "DifformCore", targets: ["DifformCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
    ],
    targets: [
        // The core is in the Swift 6 language mode, with its data-race checks; the app follows.
        .target(name: "DifformCore", path: "Sources/DifformCore", swiftSettings: [.swiftLanguageMode(.v6)]),
        .executableTarget(
            name: "Difform",
            dependencies: appDependencies,
            path: "Sources/Difform",
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .executableTarget(
            name: "DifformCLI",
            dependencies: ["DifformCore"],
            path: "Sources/DifformCLI"
        ),
        .executableTarget(
            name: "DifformMCP",
            dependencies: ["DifformCore"],
            path: "Sources/DifformMCP"
        ),
        .testTarget(
            name: "DifformCoreTests",
            dependencies: ["DifformCore"],
            path: "Tests/DifformCoreTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
