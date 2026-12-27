import SwiftUI

/// The scarab — the ancient Egyptian beetle amulet, faience and lapis in
/// hammered gold (Artwork/scarab/, provenance in GENERATION-LOG.md). Two
/// registered 1344×1024 layers: the resting beetle, and the spread wings of
/// the pectoral form that unfurl from behind it for the ritual. The wings
/// are deliberately NOT the persistent state: the historical three-piece
/// winged form was specifically funerary, so the charm rests as the plain
/// scarab of becoming and rejuvenation, and the wings are a moment.
/// Composite verified: body over wings == the full master exactly (0 of
/// 5.5M channel values off). Cord attaches at the bail hole, measured
/// centroid (672, 232) → attach 0.227 of the frame.
struct ScarabView: View {
    /// Full canvas scaled so the beetle body (421px) sits at 44pt.
    static let size = CGSize(width: 140.5, height: 107.0)

    private static func layer(_ name: String) -> NSImage? {
        guard let url = AppResources.bundle.url(forResource: name, withExtension: "png")
        else { return nil }
        return NSImage(contentsOf: url)
    }
    private static let bodyLayer = layer("scarab-body")
    private static let wingsLayer = layer("scarab-wings")

    /// Wall-clock start of the current wing flare; nil/expired = at rest.
    /// Static so the ritual triggers it without plumbing (all instances
    /// flare together — the gallery joins in, which is a feature).
    private static var flareStartedAt: Date?
    static let flareDuration = 3.4

    static func beginFlare() { flareStartedAt = Date() }

    /// The physics tick, passed in by CharmView — without a changing stored
    /// property SwiftUI skips body re-evaluation entirely (the maneki-arm
    /// lesson) and the flare would freeze on its first frame.
    var tick = 0

    /// 0 = tucked, 1 = fully spread: a smooth unfurl (~0.6s), a held
    /// glide, and a gentle tuck back — no snap at either end.
    private var flare: Double {
        guard let start = Self.flareStartedAt else { return 0 }
        let t = Date().timeIntervalSince(start)
        guard t >= 0, t < Self.flareDuration else { return 0 }
        func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
            let u = min(max((x - a) / (b - a), 0), 1)
            return u * u * (3 - 2 * u)
        }
        return smooth(0, 0.6, t) * (1 - smooth(2.5, 3.4, t))
    }

    var body: some View {
        let f = flare
        ZStack {
            if f > 0, let wings = Self.wingsLayer {
                Image(nsImage: wings)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    // unfurl outward from behind the body: mostly a
                    // horizontal spread (2D transforms only — the offscreen
                    // render path drops CA filters and 3D projections)
                    .scaleEffect(x: 0.3 + 0.7 * f, y: 0.85 + 0.15 * f)
                    .opacity(f)
            }
            if let body = Self.bodyLayer {
                Image(nsImage: body)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
            // The cord's end: the cord runs in front of the gold bail's
            // top bar (measured: outer top y 19.0, hole top y 21.5, hole
            // centre y 24.9) and dips into the opening, tip rounded —
            // looped around the bar.
            CordTipView(from: CGPoint(x: 70.25, y: 19.2),
                        to: CGPoint(x: 70.25, y: 25.0))
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
