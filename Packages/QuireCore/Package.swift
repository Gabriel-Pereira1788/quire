// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuireCore",
    platforms: [.macOS("26.0"), .iOS("26.0")],
    products: [
        .library(name: "QuireReview", targets: ["QuireReview"])
    ],
    targets: [
        .target(name: "QuireReview"),
        .testTarget(name: "QuireReviewTests", dependencies: ["QuireReview"])
    ]
)
