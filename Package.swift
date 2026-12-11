// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ImageInspector",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ImageInspector",
            dependencies: ["PanelDetection"],
            path: "Sources/ImageInspector"
        ),
        // Panel detection and reading order. No UI or AppKit dependency, so it can be unit-tested.
        .target(
            name: "PanelDetection",
            path: "Sources/PanelDetection"
        ),
        .testTarget(
            name: "PanelDetectionTests",
            dependencies: ["PanelDetection"],
            path: "Tests/PanelDetectionTests"
        ),
        .testTarget(
            name: "ImageInspectorTests",
            dependencies: ["ImageInspector"],
            path: "Tests/ImageInspectorTests"
        )
    ]
)
