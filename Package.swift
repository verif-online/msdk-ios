// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VerifSDK",
    platforms: [.iOS(.v14)],
    products: [
        .library(
            name: "VerifSDK",
            targets: ["VerifSDK", "VerifSDKResourceCarrier"]
        ),
    ],
    targets: [
        .binaryTarget(
            name: "VerifSDK",
            url: "https://github.com/verif-online/msdk-ios/releases/download/0.5.0/VerifSDK-0.5.0-e7dd0b5.xcframework.zip",
            checksum: "7d4674139cb773c1653c963184e38a00c7c14ab11e3564eb49adfd3c08c30e55"
        ),
        .target(
            name: "VerifSDKResourceCarrier",
            resources: [.copy("VerifSDKResources.bundle")]
        ),
    ]
)
