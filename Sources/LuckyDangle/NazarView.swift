import SwiftUI

/// The nazar boncuğu — the flagship, and for a year the only charm drawn
/// from a font: Apple's 🧿. That glyph does not travel. Windows draws it
/// flat in Segoe UI Emoji, the website depends on whatever font the
/// visitor has, and the Mac's own gallery showed something different from
/// the menu icon. So it became a master like every other charm: a 1024px
/// glass render (Artwork/nazar/nazar-master.png, Codex-generated Aug 21
/// 2026 to match the Apple emoji's idiom minus its stem), shipped
/// identically to the Mac, the website and Windows.
///
/// It has no loop. The cord ends 15% into the disc and the glass covers
/// it — a bead strung on thread, exactly how the emoji hung.
struct NazarView: View {
    static let size = CGSize(width: 64, height: 64)

    private static let master: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "nazar-master",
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
            } else {
                // The glyph it replaced, so a missing resource is visible
                // rather than an empty cord.
                Text(verbatim: "🧿").font(.system(size: 58))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
