import SwiftUI

/// A Finnish rye-straw mobile. Its ritual catches an imagined current of air:
/// the open geometry turns gently around its hanging point, then comes to rest.
struct HimmeliView: View {
    static let size = CGSize(width: 64, height: 84)
    static let attach = UnitPoint(x: 0.5, y: 0.05)
    static let turnDuration = 5.8

    private static var turnStartedAt: Date?
    static func beginTurn() { turnStartedAt = Date() }

    var tick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let artwork: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "himmeli-master",
                                                withExtension: "png")
        else { return nil }
        return NSImage(contentsOf: url)
    }()

    private var turnState: (width: Double, sway: Double, depth: Double,
                            light: Double, shadowX: Double) {
        let resting = (width: 1.0, sway: 0.0, depth: 0.0,
                       light: 0.0, shadowX: 0.0)
        guard !reduceMotion, let start = Self.turnStartedAt else { return resting }
        let t = Date().timeIntervalSince(start)
        guard t >= 0, t < Self.turnDuration else { return resting }
        let u = t / Self.turnDuration
        // One slow left-right yaw arc. Keeping most of the painted width avoids
        // turning the open structure into a flat card at the side poses. A
        // restrained light-and-shadow shift supplies the missing depth cue.
        let eased = u * u * (3 - 2 * u)
        let orbit = sin(2 * Double.pi * eased)
        let depth = abs(orbit)
        return (
            width: 1 - 0.18 * depth,
            sway: 1.8 * orbit * sin(Double.pi * u),
            depth: depth,
            light: -0.03 * orbit,
            shadowX: -1.2 * orbit
        )
    }

    var body: some View {
        Group {
            if let artwork = Self.artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    // A shallow perspective squeeze, tiny body sway and moving
                    // shadow read as a gentle suspended turn. Both geometric
                    // transforms stay pinned to the top straw joint.
                    .scaleEffect(x: turnState.width, y: 1, anchor: Self.attach)
                    .rotationEffect(.degrees(turnState.sway), anchor: Self.attach)
                    .brightness(turnState.light)
                    .shadow(color: .black.opacity(0.12 * turnState.depth),
                            radius: 0.8,
                            x: turnState.shadowX,
                            y: 0.7 * turnState.depth)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityLabel("Finnish himmeli straw mobile")
    }
}
