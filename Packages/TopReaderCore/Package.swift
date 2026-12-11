// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TopReaderCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TopReaderCore", type: .static, targets: ["TopReaderCore"])],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-markdown.git", exact: "0.7.3")
    ],
    targets: [
        .target(name: "TopReaderCore", dependencies: [
            .product(name: "Markdown", package: "swift-markdown")
        ]),
        .testTarget(name: "TopReaderCoreTests", dependencies: ["TopReaderCore"])
    ]
)
