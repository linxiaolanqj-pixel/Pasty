// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Pasty",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Pasty", targets: ["Pasty"])
    ],
    targets: [
        .executableTarget(
            name: "Pasty",
            path: "Sources/Pasty",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
