// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SwiftFreeCli",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "SwiftFreeCli",
            path: "Sources/SwiftFreeCli"
        )
    ]
)
