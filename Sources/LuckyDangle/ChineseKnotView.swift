import SwiftUI

/// A Páncháng jié woven as one continuous red cord. Its ritual is
/// one deliberate cinch: the knot draws down, holds, and slowly settles.
struct ChineseKnotView: View {
    static let size = CGSize(width: 64, height: 84)
    static let attach = UnitPoint(x: 0.5, y: 0.10)
    static let cinchDuration = 5.6

    private static var cinchStartedAt: Date?
    static func beginCinch() { cinchStartedAt = Date() }

    var tick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let artwork: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "chinese-knot-master",
                                                withExtension: "png")
        else { return nil }
        return NSImage(contentsOf: url)
    }()

    private var cinch: Double {
        guard !reduceMotion, let start = Self.cinchStartedAt else { return 0 }
        let t = Date().timeIntervalSince(start)
        guard t >= 0, t < Self.cinchDuration else { return 0 }
        if t < 0.45 {
            return sin((t / 0.45) * .pi / 2)
        }
        if t < 0.85 { return 1 }
        let release = min((t - 0.85) / (Self.cinchDuration - 0.85), 1)
        return pow(1 - release, 2)
    }

    private var settleAngle: Angle {
        guard !reduceMotion, let start = Self.cinchStartedAt else { return .zero }
        let t = Date().timeIntervalSince(start)
        guard t >= 0, t < Self.cinchDuration else { return .zero }
        let envelope = pow(max(1 - t / Self.cinchDuration, 0), 1.35)
        return .degrees(7.5 * envelope * sin(2 * .pi * 1.35 * t))
    }

    /// The cord's end: a bound join seizing the brown cord onto the silk
    /// loop's apex (measured: outer top y 1.6, opening top y 2.9) — dark
    /// red turns, the knot's own thread, where metal would ring false.
    /// Drawn OUTSIDE the cinch transforms so it stays glued to the rope
    /// end; the wraps are tall enough that the apex remains covered
    /// through the cinch's 3.8px dip.
    private static let bindingCenter = CGPoint(x: 32.0, y: 4.3)
    private static let bindingTurns = [
        Color(red: 0.42, green: 0.08, blue: 0.07),
        Color(red: 0.68, green: 0.17, blue: 0.13),
        Color(red: 0.42, green: 0.08, blue: 0.07),
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let artwork = Self.artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(x: 1 - 0.18 * cinch,
                                 y: 1 + 0.10 * cinch,
                                 anchor: Self.attach)
                    .offset(y: 3.8 * cinch)
                    .rotationEffect(settleAngle, anchor: Self.attach)
            }
            CordBindingView(center: Self.bindingCenter, turns: Self.bindingTurns)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityLabel("Páncháng jié auspicious knot")
    }
}
