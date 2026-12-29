// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Librune",
    platforms: [.macOS(.v14)],
    dependencies: [.package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.21")],
    targets: [
        .executableTarget(name: "Librune", dependencies: ["ZIPFoundation"], path: "App"),
        .testTarget(name: "LibruneTests", dependencies: ["Librune"], path: "Tests"),
    ],
    swiftLanguageModes: [.v5]
)
