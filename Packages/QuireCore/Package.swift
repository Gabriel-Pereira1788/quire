// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QuireCore",
    platforms: [.macOS("26.0"), .iOS("26.0")],
    products: [
        .library(name: "QuireAI", targets: ["QuireAI"]),
        .library(name: "QuireAssistant", targets: ["QuireAssistant"]),
        .library(name: "QuireDocuments", targets: ["QuireDocuments"]),
        .library(name: "QuireEditor", targets: ["QuireEditor"]),
        .library(name: "QuireSettings", targets: ["QuireSettings"]),
        .library(name: "QuireDomain", targets: ["QuireDomain"]),
        .library(name: "QuireDesignTokens", targets: ["QuireDesignTokens"]),
        .library(name: "QuirePersistence", targets: ["QuirePersistence"]),
        .library(name: "QuireReview", targets: ["QuireReview"]),
        .library(name: "QuireSync", targets: ["QuireSync"]),
        .library(name: "QuireRelay", targets: ["QuireRelay"])
    ],
    targets: [
        .target(name: "QuireAI", dependencies: ["QuireDomain"]),
        .testTarget(name: "QuireAITests", dependencies: ["QuireAI"]),
        .target(name: "QuireAssistant", dependencies: ["QuireAI", "QuireDomain"]),
        .testTarget(name: "QuireAssistantTests", dependencies: ["QuireAssistant"]),
        .target(name: "QuireDocuments", dependencies: ["QuireDomain"]),
        .testTarget(name: "QuireDocumentsTests", dependencies: ["QuireDocuments"]),
        .target(name: "QuireEditor", dependencies: ["QuireDesignTokens"], resources: [.copy("Fonts")]),
        .testTarget(name: "QuireEditorTests", dependencies: ["QuireEditor"]),
        .target(name: "QuireSettings", dependencies: ["QuireAI", "QuirePersistence"]),
        .testTarget(name: "QuireSettingsTests", dependencies: ["QuireSettings"]),
        .target(name: "QuireDomain"),
        .testTarget(name: "QuireDomainTests", dependencies: ["QuireDomain"]),
        .target(name: "QuireDesignTokens"),
        .testTarget(name: "QuireDesignTokensTests", dependencies: ["QuireDesignTokens"]),
        .target(name: "QuirePersistence", dependencies: ["QuireDomain"]),
        .testTarget(name: "QuirePersistenceTests", dependencies: ["QuirePersistence"]),
        .target(name: "QuireReview"),
        .testTarget(name: "QuireReviewTests", dependencies: ["QuireReview"]),
        .target(name: "QuireSync", dependencies: ["QuireDomain", "QuireDocuments", "QuirePersistence"]),
        .testTarget(name: "QuireSyncTests", dependencies: ["QuireSync"]),
        .target(name: "QuireRelay", dependencies: ["QuireDomain", "QuireSync"]),
        .testTarget(name: "QuireRelayTests", dependencies: ["QuireRelay", "QuireSync"])
    ]
)
