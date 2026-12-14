// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SwiftClient",
    platforms: [.iOS("15.5")],
    dependencies: [.package(name: "YZMonitorRunloop", path: "../..")],
    targets: [
        .executableTarget(name: "SwiftClient", dependencies: [
            .product(name: "YZMonitorRunloop", package: "YZMonitorRunloop")
        ], path: "Sources")
    ]
)
