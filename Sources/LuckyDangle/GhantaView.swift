import SwiftUI

/// A deity-free Indian bell. The ritual keeps the silhouette clean and
/// lets the painted brass body carry the complete visual ring.
struct GhantaView: View {
    static let size = CGSize(width: 64, height: 84)
    static let attach = UnitPoint(x: 0.5, y: 0.13)
    static let ringDuration = 2.2

    private static var ringStartedAt: Date?
    static func beginRing() {
        ringStartedAt = Date()
        RitualSound.playGhanta()
    }

    var tick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let artwork: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "ghanta-master",
                                                withExtension: "png")
        else { return nil }
        return NSImage(contentsOf: url)
    }()

    private var elapsed: Double? {
        guard let start = Self.ringStartedAt else { return nil }
        let t = Date().timeIntervalSince(start)
        return t >= 0 && t < Self.ringDuration ? t : nil
    }

    private var bodyAngle: Angle {
        guard !reduceMotion, let t = elapsed else { return .zero }
        return .degrees(9 * exp(-1.45 * t) * sin(2 * .pi * 2.15 * t))
    }

    /// The cord's end: the cord runs in front of the crown ring's top bar
    /// (measured: outer top y 6.0, hole top y 9.3, hole centre y 14.9)
    /// and dips into the opening, tip rounded — looped around the bar.
    /// Drawn OUTSIDE the ring rotation — the cord hangs the bell; the
    /// bell swings on it.

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let artwork = Self.artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .rotationEffect(bodyAngle, anchor: Self.attach)
            }
            CordTipView(from: CGPoint(x: 32.0, y: 5.6),
                        to: CGPoint(x: 32.0, y: 12.6))
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityLabel("Ghanta bell")
    }
}
