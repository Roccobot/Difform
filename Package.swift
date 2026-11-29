// swift-tools-version:6.2
import PackageDescription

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
    targets: [
        .target(name: "DifformCore", path: "Sources/DifformCore"),
        .executableTarget(
            name: "Difform",
            dependencies: ["DifformCore"],
            path: "Sources/Difform"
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
