// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import Foundation
import PackageDescription

// Conditionally disable SwiftLint plugin in environments without GitHub access
let useSwiftLint = ProcessInfo.processInfo.environment["USE_SWIFTLINT"] != "0"

let package = Package(
    name: "SwiftCube444ThreePhaseKit",
    platforms: [
        .macOS(.v13), .iOS(.v16), .tvOS(.v16), .watchOS(.v10)
    ],
    products: [
        .library(
            name: "SwiftCube444ThreePhaseKit",
            targets: ["SwiftCube444ThreePhaseKit"]
        ),
        .executable(
            name: "Benchmark",
            targets: ["Benchmark"]
        ),
        .executable(
            name: "Example",
            targets: ["Example"]
        ),
    ],
    dependencies: [
        .package(url: "https://codeberg.org/edmw/SwiftCube333TwoPhaseKit.git", from: "1.1.0"),
    ] + (useSwiftLint ? [
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", from: "0.65.1"),
    ] : []),
    targets: [
        .target(
            name: "SwiftCube444ThreePhaseKit",
            dependencies: ["SwiftCube333TwoPhaseKit"],
            plugins: useSwiftLint ? [.plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins")] : []
        ),
        .executableTarget(
            name: "Benchmark",
            dependencies: ["SwiftCube444ThreePhaseKit"]
        ),
        .executableTarget(
            name: "Example",
            dependencies: ["SwiftCube444ThreePhaseKit"]
        ),
        .testTarget(
            name: "SwiftCube444ThreePhaseKitTests",
            dependencies: ["SwiftCube444ThreePhaseKit", "SwiftCube333TwoPhaseKit"]
        ),
    ]
)