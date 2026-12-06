// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SwiftFree",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "SwiftFreeCore", targets: ["SwiftFreeCore"]),
        .executable(name: "SwiftFreeCli", targets: ["SwiftFreeCli"]),
        .executable(name: "SwiftFreeApp", targets: ["SwiftFreeApp"]),
    ],
    targets: [
        .target(
            name: "SwiftFreeCore",
            path: "Sources/SwiftFreeCore"
        ),
        .executableTarget(
            name: "SwiftFreeCli",
            dependencies: ["SwiftFreeCore"],
            path: "Sources/SwiftFreeCli"
        ),
        .executableTarget(
            name: "SwiftFreeApp",
            dependencies: ["SwiftFreeCore"],
            path: "Sources/SwiftFreeApp"
        ),
    ],
    swiftLanguageModes: [.v6]
)
