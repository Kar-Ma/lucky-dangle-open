import SwiftUI

/// The drishti bommai — the fierce South Indian guardian face hung to catch
/// the evil eye before it lands. The artwork is the generated painted-clay
/// master (Artwork/drishti-bommai/drishti-bommai-master.png), which won the
/// side-by-side against the 13-iteration hand-drawn SwiftUI version on
/// Aug 6 (archived in Artwork/drishti-bommai/iterations/ and git history).
/// 1024×1344 master in the 64×84 slot.
///
/// Colorways (Karthik's idea, Aug 7): real drishti bommais come in the
/// whole stall rainbow, so the ritual repaints the mask — a slow
/// cross-fade to the next color. Every colorway is a registered edit of
/// the red master with a byte-identical alpha channel (verified per
/// color), so the fade reads as repainting, never as morphing. The
/// current paint persists (`drishtiColor`) like the daruma's eyes.
struct DrishtiBommaiView: View {
    static let size = CGSize(width: 64, height: 84)

    /// SEVEN paints — the app's lucky number, Karthik's law. Red (the
    /// original master) leads; every repaint verified byte-identical in
    /// alpha and confined to the ~193k-px clay mask.
    private static let colorResources = [
        "drishti-bommai-master",
        "drishti-bommai-blue",
        "drishti-bommai-yellow",
        "drishti-bommai-green",
        "drishti-bommai-orange",
        "drishti-bommai-purple",
        "drishti-bommai-black",
    ]
    private static let colorImages: [NSImage?] = colorResources.map { name in
        AppResources.bundle.url(forResource: name, withExtension: "png")
            .flatMap { NSImage(contentsOf: $0) }
    }
    static var colorCount: Int { colorResources.count }

    static let paintKey = "drishtiColor"
    static let repaintDuration = 2.0
    private static var repaintStartedAt: Date?
    private static var fromIndex = 0

    static var currentIndex: Int {
        min(max(UserDefaults.standard.integer(forKey: paintKey), 0), colorCount - 1)
    }

    /// The ritual: advance to the next paint and start the slow cross-fade.
    static func beginRepaint() {
        fromIndex = currentIndex
        UserDefaults.standard.set((currentIndex + 1) % colorCount, forKey: paintKey)
        repaintStartedAt = Date()
    }

    /// The physics tick, passed in by CharmView — without a changing stored
    /// property SwiftUI skips body re-evaluation (the maneki-arm lesson)
    /// and the repaint would freeze mid-fade.
    var tick = 0

    private var blend: (from: Int, to: Int, f: Double) {
        let to = Self.currentIndex
        guard let start = Self.repaintStartedAt else { return (to, to, 1) }
        let t = Date().timeIntervalSince(start)
        guard t >= 0, t < Self.repaintDuration else { return (to, to, 1) }
        let u = t / Self.repaintDuration
        return (Self.fromIndex, to, u * u * (3 - 2 * u))  // smoothstep
    }

    var body: some View {
        let b = blend
        ZStack {
            if b.f < 1, let from = Self.colorImages[b.from] {
                Image(nsImage: from)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
            if b.f > 0, let to = Self.colorImages[b.to] {
                Image(nsImage: to)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .opacity(b.f)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
