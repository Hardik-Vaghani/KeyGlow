// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KeyGlow",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "KeyGlow", targets: ["KeyGlow"]),
    ],
    targets: [
        .executableTarget(
            name: "KeyGlow",
            dependencies: [],
            path: "Sources/KeyGlow",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .testTarget(
            name: "KeyGlowTests",
            dependencies: ["KeyGlow"]
        ),
    ]
)
