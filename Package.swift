// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Textract",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Textract",
            path: "Sources/Textract",
            swiftSettings: [
                .unsafeFlags(["-strict-concurrency=minimal"])
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("Vision"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
