// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "cache",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(
            name: "Cache",
            targets: ["Cache"]
        ),
        .library(
            name: "Cache Standard Library Integration",
            targets: ["Cache Standard Library Integration"]
        ),
        .library(
            name: "Cache Apple Foundation Integration",
            targets: ["Cache Apple Foundation Integration"]
        ),
    ],
    traits: [
        .trait(name: "Effect", description: "Absorbed swift-cache-effect APIs")
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/effect", branch: "main"),
        .package(url: "https://github.com/rule-codes/async-waiter", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/array",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/async",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/lock", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/buffer-ring",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/buffer-linear",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/storage",
            branch: "main",
            traits: ["Generational", "Memory"]
        ),
        .package(
            url: "https://github.com/rule-codes/memory",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/memory-allocation",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/buffer",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/queue",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/hash-table", branch: "main"),
        .package(url: "https://github.com/rule-codes/ownership-shared", branch: "main"),
        .package(url: "https://github.com/rule-codes/store", branch: "main"),
    ],
    targets: [
        .testTarget(
            name: "Absorbed swift-cache-effect Tests",
            dependencies: [
                .target(name: "Cache"),
                .product(name: "Effect", package: "effect"),
            ],
            path: "Tests/Absorbed swift-cache-effect"
        ),
        .target(
            name: "Cache",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Effect", package: "effect"),
                .product(name: "Async Waiter", package: "async-waiter"),
                .product(name: "Array Primitive", package: "array"),
                .product(name: "Array", package: "array"),
                .product(name: "Async", package: "async"),
                .product(name: "Lock", package: "lock"),
                .product(name: "Buffer Ring Primitive", package: "buffer-ring"),
                .product(
                    name: "Buffer Linear Primitive",
                    package: "buffer-linear"
                ),
                .product(name: "Storage", package: "storage"),
                .product(name: "Memory", package: "memory"),
                .product(name: "Buffer", package: "buffer"),
                .product(name: "Queue", package: "queue"),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions"
                ),
                .product(name: "Buffer Linear Bounded Primitive", package: "buffer-linear"),
                .product(name: "Memory Allocator Pool", package: "memory-allocation"),
                .product(name: "Memory Pool", package: "memory-allocation"),
                .product(name: "Memory Allocator", package: "memory-allocation"),
                .product(name: "Memory Allocator Protocol", package: "memory-allocation"),
                .product(name: "Ownership Shared Primitive", package: "ownership-shared"),
                .product(name: "Hash Table Primitive", package: "hash-table"),
                .product(name: "Store", package: "store"),
            ]
        ),
        .target(
            name: "Cache Standard Library Integration",
            dependencies: [.target(name: "Cache")]
        ),
        .target(
            name: "Cache Apple Foundation Integration",
            dependencies: [
                .target(name: "Cache"),
                .target(name: "Cache Standard Library Integration"),
            ]
        ),
        .testTarget(
            name: "Cache Tests",
            dependencies: [
                .target(name: "Cache"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Async", package: "async"),
                .product(name: "Lock", package: "lock"),
                .product(name: "Hash Table Primitive", package: "hash-table"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
