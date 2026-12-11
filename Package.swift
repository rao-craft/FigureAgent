// swift-tools-version:6.0
// FigureAgent: a diagram for a post, drawn from a short description, as a Granite agent package. One word, `figure`,
// and three actions: `draw` takes a title, a few boxes and arrows and one of four layouts (flow, compare, code, lanes),
// measures every word with CoreText, places everything itself, and writes one SVG into `public/blog-assets/<slug>/`;
// `read` gives back the description a figure carries; `check` measures a folder's figures again. No model, no internet,
// nothing kept. The machinery is a library of its own, FigureCore (no Granite), with the `figure` command beside it.

import PackageDescription

let package = Package(
    name: "FigureAgent",
    // CoreText and AppKit's fonts, nothing newer: macOS 14.
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "FigureAgent", targets: ["FigureAgent"]),
        .library(name: "FigureCore", targets: ["FigureCore"]),
        .executable(name: "figure", targets: ["figure"]),
    ],
    dependencies: [
        // PIN: GRANITE AT A REVISION (2026-12-11). An installer resolves the runner afresh, so a branch would build
        //      whatever Granite's main is that day; this is the one figure is tested against (declared actions, the
        //      answer held to its action).
        .package(url: "https://github.com/riteshpakala/Granite.git", revision: "cffe0f13c5e57c32ef25ccfff92278c43ba3986a"),
    ],
    targets: [
        // The machinery, extractable on its own: the description, the measuring, the four layouts, the drawing, the
        // reading back. No Granite.
        .target(
            name: "FigureCore",
            swiftSettings: [.swiftLanguageMode(.v6)]),
        .target(
            name: "FigureAgent",
            dependencies: ["FigureCore", .product(name: "GraniteAgents", package: "Granite")],
            swiftSettings: [.swiftLanguageMode(.v6)]),
        // `figure draw spec.json`: the same drawing from a terminal, by hand.
        .executableTarget(
            name: "figure",
            dependencies: ["FigureCore"],
            swiftSettings: [.swiftLanguageMode(.v6)]),
        // The descriptions the tests draw, shared by both suites; no product.
        .target(
            name: "FigureTestSupport",
            dependencies: ["FigureCore"],
            path: "Tests/FigureTestSupport",
            swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(
            name: "FigureCoreTests",
            dependencies: ["FigureCore", "FigureTestSupport"],
            swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(
            name: "FigureAgentTests",
            dependencies: ["FigureAgent", "FigureCore", "FigureTestSupport", .product(name: "GraniteAgents", package: "Granite")],
            swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
