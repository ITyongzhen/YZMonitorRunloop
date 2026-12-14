// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "YZMonitorRunloop",
    platforms: [.iOS("15.5")],
    products: [
        .library(name: "YZMonitorRunloop", targets: ["YZMonitorRunloop"])
    ],
    dependencies: [
        .package(url: "https://github.com/ZipArchive/ZipArchive.git", from: "2.6.0")
    ],
    targets: [
        .target(
            name: "YZMonitorRunloop",
            dependencies: [.product(name: "ZipArchive", package: "ZipArchive")]
        )
    ]
)
