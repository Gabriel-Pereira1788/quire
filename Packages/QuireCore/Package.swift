// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuireCore",
    platforms: [.macOS("26.0"), .iOS("26.0")],
    products: [
        .library(name: "QuireAI", targets: ["QuireAI"]),
        .library(name: "QuireDomain", targets: ["QuireDomain"]),
        .library(name: "QuireDesignTokens", targets: ["QuireDesignTokens"]),
        .library(name: "QuirePersistence", targets: ["QuirePersistence"]),
        .library(name: "QuireReview", targets: ["QuireReview"])
    ],
    targets: [
        .target(name: "QuireAI", dependencies: ["QuireDomain"]),
        .testTarget(name: "QuireAITests", dependencies: ["QuireAI"]),
        .target(name: "QuireDomain"),
        .testTarget(name: "QuireDomainTests", dependencies: ["QuireDomain"]),
        .target(name: "QuireDesignTokens"),
        .testTarget(name: "QuireDesignTokensTests", dependencies: ["QuireDesignTokens"]),
        .target(name: "QuirePersistence", dependencies: ["QuireDomain"]),
        .testTarget(name: "QuirePersistenceTests", dependencies: ["QuirePersistence"]),
        .target(name: "QuireReview"),
        .testTarget(name: "QuireReviewTests", dependencies: ["QuireReview"])
    ]
)
