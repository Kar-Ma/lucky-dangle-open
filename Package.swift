// swift-tools-version: 5.9
import Foundation
import PackageDescription

// Build channel (STORES.md): `direct` is the default — the DMG sold at
// luckydangle.app, updated by Sparkle. `mas` is the Mac App Store variant:
// sandboxed, no Sparkle, no private cursor API, no purchase nudge. Select
// it with LUCKYDANGLE_BUILD_CHANNEL=mas (scripts/make-mas.sh does, on its
// own scratch path so the two channels never share a manifest cache); the
// code sees the choice as the LUCKYDANGLE_MAS compile flag.
let buildChannel = ProcessInfo.processInfo.environment["LUCKYDANGLE_BUILD_CHANNEL"] ?? "direct"
guard ["direct", "mas"].contains(buildChannel) else {
    fatalError("LUCKYDANGLE_BUILD_CHANNEL must be 'direct' or 'mas', not '\(buildChannel)'")
}
let isMacAppStore = buildChannel == "mas"

var appDependencies: [Target.Dependency] = [
    "LicensingCore",
    .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
]
if !isMacAppStore {
    // Sparkle stays a package dependency on both channels (so
    // Package.resolved never churns); only the direct app links it.
    appDependencies.append(.product(name: "Sparkle", package: "Sparkle"))
}

let package = Package(
    name: "LuckyDangle",
    platforms: [.macOS(.v14)],
    dependencies: [
        // Vendored (decision logged in PROJECT.md): sindresorhus/
        // KeyboardShortcuts 2.4.0, in Vendor/ with its #Preview blocks
        // stripped — the preview macro plugin ships only with full Xcode,
        // and this machine originally built with Command Line Tools.
        .package(path: "Vendor/KeyboardShortcuts"),
        // Sparkle drives auto-updates for the direct-distributed app (ship
        // kit, Aug 2026). The updater only wakes in the packaged bundle;
        // make-app.sh embeds Sparkle.framework in Contents/Frameworks.
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
    ],
    targets: [
        // Verify-only Ed25519 core for the optional "Make it yours"
        // ownership stamp. No signing, no network, no gating.
        .target(name: "LicensingCore", path: "Sources/LicensingCore"),
        .testTarget(
            name: "LicensingCoreTests",
            dependencies: ["LicensingCore"],
            path: "Tests/LicensingCoreTests"
        ),
        .testTarget(name: "PhotoCharmTests", dependencies: ["LuckyDangle"], path: "Tests/PhotoCharmTests"),
        .executableTarget(
            name: "LuckyDangle",
            dependencies: appDependencies,
            path: "Sources/LuckyDangle",
            resources: [
                .copy("Resources/daruma-blank-master.png"),
                .copy("Resources/drishti-bommai-master.png"),
                .copy("Resources/drishti-bommai-blue.png"),
                .copy("Resources/drishti-bommai-yellow.png"),
                .copy("Resources/drishti-bommai-green.png"),
                .copy("Resources/drishti-bommai-orange.png"),
                .copy("Resources/drishti-bommai-purple.png"),
                .copy("Resources/drishti-bommai-black.png"),
                .copy("Resources/karthik-creator-charm-master.png"),
                .copy("Resources/hamsa-master-coral-eye.png"),
                .copy("Resources/maneki-neko-body.png"),
                .copy("Resources/maneki-neko-arm.png"),
                .copy("Resources/horseshoe-yoke-master.png"),
                .copy("Resources/nimbu"),
                .copy("Resources/scarab-body.png"),
                .copy("Resources/scarab-wings.png"),
                .copy("Resources/nimbu-dried"),
                .copy("Resources/horse-head-leather-bead-master.png"),
                .copy("Resources/ghanta-master.png"),
                .copy("Resources/chinese-knot-master.png"),
                .copy("Resources/himmeli-master.png"),
                .copy("Resources/snow-pine.png"),
                .copy("Resources/snow-town.png"),
                .copy("Resources/snow-globe.png"),
                .copy("Resources/mistletoe.png"),
                .copy("Resources/globe-water.js"),
                .copy("Resources/nazar-master.png"),
                .copy("Resources/app-icon-master.png"),
                .copy("Resources/ghanta-ring.wav"),
                .copy("Resources/locket-master.png"),
                .copy("Resources/locket-lid.png"),
                .copy("Resources/locket-oval-lid.png"),
                .copy("Resources/locket-rectangle-lid.png"),
                .copy("Resources/locket-oval-shell.png"),
                .copy("Resources/locket-rectangle-shell.png"),

                .copy("Resources/photo-sample.png"),
                .copy("Resources/photo-clip.png"),
                .copy("Resources/Caveat.ttf"),
                .copy("Resources/Caveat-OFL.txt"),
            ],
            swiftSettings: [
                .define(isMacAppStore ? "LUCKYDANGLE_MAS" : "LUCKYDANGLE_DIRECT"),
            ]
        )
    ]
)
