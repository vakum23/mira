// swift-tools-version: 6.2
import PackageDescription

// MiraKit holds everything except the thin app targets.
// Layers, each depending only on the ones below it:
//   MiraFeatures → MiraDesign → MiraDomain → MiraModel → MiraCore
// MiraCore is plain Swift with no Apple-only frameworks, so its tests also run on Linux.
let package = Package(
    name: "MiraKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .watchOS(.v26),
    ],
    products: [
        .library(name: "MiraCore", targets: ["MiraCore"]),
        .library(name: "MiraModel", targets: ["MiraModel"]),
        .library(name: "MiraDomain", targets: ["MiraDomain"]),
        .library(name: "MiraDesign", targets: ["MiraDesign"]),
        .library(name: "MiraFeatures", targets: ["MiraFeatures"]),
        .library(name: "MiraPreviewData", targets: ["MiraPreviewData"]),
    ],
    targets: [
        .target(name: "MiraCore"),
        .target(name: "MiraModel", dependencies: ["MiraCore"]),
        .target(name: "MiraDomain", dependencies: ["MiraCore", "MiraModel"]),
        .target(
            name: "MiraDesign",
            dependencies: ["MiraCore", "MiraModel", "MiraDomain"],
            resources: [.process("Resources")]
        ),
        .target(name: "MiraPreviewData", dependencies: ["MiraCore", "MiraModel", "MiraDomain"]),
        .target(name: "MiraFeatures", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraDesign", "MiraPreviewData"]),

        .testTarget(name: "MiraCoreTests", dependencies: ["MiraCore"]),
        .testTarget(name: "MiraDomainTests", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraPreviewData"]),
    ],
    swiftLanguageModes: [.v6]
)
