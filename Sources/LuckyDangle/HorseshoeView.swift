import SwiftUI

/// The horseshoe — hand-forged iron, hung points-up so the luck cannot spill.
/// The artwork is the generated yoke master (Artwork/horseshoe/horseshoe-yoke-master.png,
/// provenance in Artwork/GENERATION-LOG.md): the approved shoe (verified
/// pixel-identical, offset dy 313 on the taller canvas) plus a forged-iron
/// hanging yoke — two riveted rods meeting at a ring — generated in one
/// piece after the drawn V-bridle cord read as rigid (Karthik, Aug 7; a
/// metal yoke is honestly rigid, a cord isn't). Seven nail holes and the
/// shoe's opening are genuinely transparent. The cord meets the ring at its
/// hole, measured at (515, 244) of 1024×1344 → attach 0.18.
struct HorseshoeView: View {
    static let size = CGSize(width: 64, height: 84)

    private static let master: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "horseshoe-yoke-master",
                                          withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    /// Ring geometry in frame points, from the measured hole centroid
    /// (515, 244) and hole radius ~39px: hole centre y 15.25, top bar
    /// ≈ y 10.4–12.9 — the cord tip crosses the bar and dips into the
    /// hole so the rope reads as tied through instead of ending mid-air.

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let master = Self.master {
                Image(nsImage: master)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: Self.size.width, height: Self.size.height)
            }
            // The cord's end: the cord runs in front of the ring's top
            // bar and dips into the open hole, tip rounded — looped
            // around the bar. The rope from CharmView hands off just
            // above (attach 0.12).
            CordTipView(from: CGPoint(x: 32.2, y: 9.7),
                        to: CGPoint(x: 32.2, y: 14.3))
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
