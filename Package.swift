// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "FlowCore", platforms: [.macOS(.v13)], targets: [
    .target(name: "FlowCore", path: "Shared/Core"),
    .testTarget(name: "FlowTests", dependencies: ["FlowCore"], path: "Tests")
])
