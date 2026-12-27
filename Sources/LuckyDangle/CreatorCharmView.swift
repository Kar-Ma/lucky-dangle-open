import SwiftUI

/// The curator — a sculpted-clay bust of Karthik with a brass bail, hanging
/// only in the About pane (Artwork/creator/, provenance in
/// GENERATION-LOG.md). The museum's final easter egg: every collection
/// eventually hangs its curator. 1024×1344 master in the 64×84 slot; the
/// cord meets the bail at its hole, measured centroid (511, 121) → y 0.09.
struct CreatorCharmView: View {
    static let size = CGSize(width: 64, height: 84)

    private static let master: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "karthik-creator-charm-master",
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
