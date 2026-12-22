// swift-tools-version: 6.2
import PackageDescription

// MiraKit holds everything except the thin app targets.
// Layers, each depending only on the ones below it:
//   MiraFeatures → MiraDesign / MiraServices → MiraDomain → MiraModel → MiraCore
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
        .library(name: "MiraParse", targets: ["MiraParse"]),
        .library(name: "MiraServices", targets: ["MiraServices"]),
        .library(name: "MiraDesign", targets: ["MiraDesign"]),
        .library(name: "MiraFeatures", targets: ["MiraFeatures"]),
        .library(name: "MiraPreviewData", targets: ["MiraPreviewData"]),
    ],
    targets: [
        .target(name: "MiraCore"),
        .target(name: "MiraModel", dependencies: ["MiraCore"]),
        .target(name: "MiraDomain", dependencies: ["MiraCore", "MiraModel", "MiraParse"]),
        // Capture → recognised text → parsed lines. The rules are plain Swift (Linux-testable);
        // the on-device model and Vision live behind #if canImport.
        .target(name: "MiraParse", dependencies: ["MiraCore"]),
        // EventKit, HealthKit and notifications, each behind a protocol with a fixed stand-in.
        .target(name: "MiraServices", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraParse"]),
        .target(
            name: "MiraDesign",
            dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraParse"],
            resources: [.process("Resources")]
        ),
        .target(name: "MiraPreviewData", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraServices"]),
        .target(name: "MiraFeatures", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraParse", "MiraServices", "MiraDesign", "MiraPreviewData"]),

        .testTarget(name: "MiraCoreTests", dependencies: ["MiraCore"]),
        .testTarget(name: "MiraParseTests", dependencies: ["MiraCore", "MiraParse"]),
        // Every shared MiraDesign piece measured on its own at five widths, every text size, light
        // and dark (component tests): a layout break fails `swift test`.
        // The sheets and the schedule are built over the made-up test planners, so it reaches the
        // features and the preview data too.
        .testTarget(name: "MiraDesignTests", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraDesign", "MiraServices",
                                                            "MiraPreviewData", "MiraFeatures"]),
        .testTarget(name: "MiraDomainTests", dependencies: ["MiraCore", "MiraModel", "MiraDomain", "MiraParse", "MiraServices", "MiraPreviewData", "MiraDesign", "MiraFeatures"],
                    exclude: ["DesignGuardAllowlist.txt"]),
    ],
    swiftLanguageModes: [.v6]
)
