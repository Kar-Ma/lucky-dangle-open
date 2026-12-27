import SwiftUI

/// The hamsa — the open protective hand of the Middle East and North
/// Africa, hung fingers-down as tradition has it. The artwork is the
/// generated coral-eye enamel-and-gold master
/// (Artwork/hamsa/hamsa-master-coral-eye.png, provenance in
/// Artwork/GENERATION-LOG.md), which replaced the flat Apple 🪬 glyph on
/// Aug 7 — the glyph read as the odd one out beside the painted masters.
/// 1024×1344 master in the 64×84 slot; the cord meets the pendant at its
/// hammered-gold bail (hole measured at y 0.119 of the canvas).
struct HamsaView: View {
    static let size = CGSize(width: 64, height: 84)

    private static let master: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "hamsa-master-coral-eye",
                                          withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        ZStack {
            if let master = Self.master {
                Image(nsImage: master)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
