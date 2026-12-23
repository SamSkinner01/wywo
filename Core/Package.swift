// swift-tools-version: 6.0
import PackageDescription

// Pure logic shared by the app and its extensions.
// No UI, no Screen Time frameworks, and no `Date()`: callers pass the clock, calendar and time zone.
let package = Package(
    name: "Core",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Core", targets: ["Core"]),
    ],
    targets: [
        .target(name: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
    ]
)
