// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "ZikrBreak",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ZikrBreak",
            path: "Sources/ZikrBreak",
            resources: [
                .process("Resources")
            ]
        ),
    ]
)