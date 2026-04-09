// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FreeApp",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "FreeApp",
            path: "Sources/FreeApp"
        )
    ]
)
