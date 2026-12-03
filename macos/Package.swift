// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ArcImageMac",
    defaultLocalization: "en",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .library(name: "ArcImageCore", targets: ["ArcImageCore"]),
        .executable(name: "ArcImage", targets: ["ArcImageApp"])
    ],
    targets: [
        .target(
            name: "ArcImageCore",
            path: "Sources/ArcImageCore"
        ),
        .executableTarget(
            name: "ArcImageApp",
            dependencies: ["ArcImageCore"],
            path: "Sources/ArcImageApp"
        ),
        .testTarget(
            name: "ArcImageCoreTests",
            dependencies: ["ArcImageCore"],
            path: "Tests/ArcImageCoreTests"
        )
    ]
)
