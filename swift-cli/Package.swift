// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FreeCLI",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "FreeCLI",
path: "Sources/FreeCLI"
        )
    ]
)
