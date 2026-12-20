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
            url: "https://github.com/verif-online/msdk-ios/releases/download/0.5.0/VerifSDK-0.5.0-e6a02a6.xcframework.zip",
            checksum: "52c928516fe0ecc64feda2ece87fd34f60c17d6f95ea9a72962930d14af89157"
        ),
        .target(
            name: "VerifSDKResourceCarrier",
            resources: [.copy("VerifSDKResources.bundle")]
        ),
    ]
)
