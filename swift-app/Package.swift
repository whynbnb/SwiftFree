// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SwiftFree",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "SwiftFree",
            path: "Sources/SwiftFreeApp"
        )
    ]
)
