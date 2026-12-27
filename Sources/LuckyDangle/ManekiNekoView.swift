import SwiftUI

/// The maneki-neko — the Japanese beckoning cat, right paw raised to invite
/// good fortune in. Two generated bitmap layers (Artwork/maneki-neko/animation/,
/// provenance in Artwork/GENERATION-LOG.md): a complete body and the raised
/// arm, identically registered on the same 1024×1344 canvas, so the arm can
/// pivot at the shoulder for the beckoning-wave ritual. The arm's rounded
/// stump rides over the body's reconstructed shoulder; rotation verified
/// seam-free to ±14° at display scale.
struct ManekiNekoView: View {
    static let size = CGSize(width: 64, height: 84)

    /// Shoulder pivot: centroid of the arm∧body overlap region, measured
    /// from the layers ((248.9, 767.8) on the 1024×1344 canvas) — measured,
    /// not eyeballed, per the daruma pupil lesson.
    static let armPivot = UnitPoint(x: 0.2431, y: 0.5713)

    /// Wall-clock start of the current beckoning wave; nil/expired = at rest.
    /// Static so the ritual can trigger it without plumbing state through
    /// CharmView — every instance (main charm, gallery minis) waves together.
    private static var waveStartedAt: Date?
    static let waveDuration = 11.0

    static func beginWave() { waveStartedAt = Date() }

    /// Current stroke strength, 0 (rest) to ~1 (deepest beckon), running the
    /// long wind-down of the battery cats: near-full strokes at first, then
    /// depth AND stroke rate ease off together until it settles (~11s). The
    /// envelope (1-u²)² tapers gently and reaches exactly zero with zero
    /// slope at the end — no cut, no snap. The phase term is a mild chirp:
    /// stroke rate 2.0/s at the start slowing to ~1.1/s as it dies (the
    /// frequency is the derivative 2.0 - 0.08t). All three motion cues
    /// below derive from this one signal.
    private var stroke: Double {
        guard let start = Self.waveStartedAt else { return 0 }
        let t = Date().timeIntervalSince(start)
        guard t >= 0, t < Self.waveDuration else { return 0 }
        let u = t / Self.waveDuration
        let amp = (1 - u * u) * (1 - u * u)
        return 0.5 * (1 - cos(2 * .pi * (2.0 * t - 0.04 * t * t))) * amp
    }

    /// The physics tick, passed in by CharmView. The wave needs no timer of
    /// its own — but without a stored property that changes, every instance
    /// of this view compares equal and SwiftUI skips re-evaluating body
    /// (static state is invisible to its diffing), freezing the arm. The
    /// tick makes each frame a distinct value so armAngle re-reads the clock.
    var tick = 0

    /// The beckon is a forward tip of the arm from the shoulder, faked in 2D
    /// with three cues that only read as rotation together (any one alone
    /// reads as squashing): the paw drops (vertical compression toward the
    /// shoulder line, down to ~cos 45° at full stroke), widens a touch as it
    /// comes toward the viewer, and curls slightly inward toward the body.
    /// rotation3DEffect would do this for real, but it drew the arm detached
    /// at the canvas corner in the offscreen render path — 2D transforms are
    /// safe in every path. Never bends backward past upright.
    private var armDip: CGFloat { 1 - 0.30 * stroke }
    private var armBulge: CGFloat { 1 + 0.07 * stroke }
    private var armCurl: Angle { .degrees(7 * stroke) }

    private static func layer(_ name: String) -> NSImage? {
        guard let url = AppResources.bundle.url(forResource: name, withExtension: "png")
        else { return nil }
        return NSImage(contentsOf: url)
    }
    private static let bodyLayer = layer("maneki-neko-body")
    private static let armLayer = layer("maneki-neko-arm")

    var body: some View {
        ZStack {
            if let body = Self.bodyLayer, let arm = Self.armLayer {
                Image(nsImage: body)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                Image(nsImage: arm)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    // All anchored on the shoulder: the stump ON the pivot
                    // line stays put, so no seam to expose (in-plane rotation
                    // verified seam-free to ±14°; the curl peaks at 7°).
                    .scaleEffect(x: armBulge, y: armDip, anchor: Self.armPivot)
                    .rotationEffect(armCurl, anchor: Self.armPivot)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
