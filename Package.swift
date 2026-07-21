// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Momentum",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .iOSApplication(
            name: "Momentum",
            targets: ["MomentumApp"],
            bundleIdentifier: "com.momentum.app",
            version: "1.0.0",
            infoPlist: .file(path: "Momentum/Info.plist"),
            supportedDestinations: [.iPhone, .iPad]
        )
    ],
    targets: [
        .executableTarget(
            name: "MomentumApp",
            path: "Momentum"
        )
    ]
)
