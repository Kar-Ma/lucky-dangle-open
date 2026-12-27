import SwiftUI

/// The regenerated nimbu-mirchi elements: a generated sprite sheet
/// (Artwork/nimbu-mirchi/sheets/nimbu-mirchi-sprite-sheet.png, provenance in GENERATION-LOG.md)
/// sliced into nine independent bitmaps (scripts + measurements in the log)
/// — seven genuinely different chilies (the uniformity of the drawn set was
/// the complaint that started this), one lemon, one coal. Won the Aug 7
/// side-by-side against the drawn original (the drishti procedure; the
/// drawn garland retired to git history + Artwork/nimbu-mirchi/
/// retired-drawn/). The garland physics is untouched: each element still
/// rides its own rope station.
enum NimbuSprites {
    static func image(_ name: String, in subdir: String = "nimbu") -> NSImage? {
        guard let url = AppResources.bundle.url(forResource: name, withExtension: "png",
                                          subdirectory: subdir) else { return nil }
        return NSImage(contentsOf: url)
    }
    static let chilies: [NSImage?] = (1...7).map { image("nimbu-chili-\($0)") }
    static let lemon = image("nimbu-lemon")
    static let coal = image("nimbu-coal")

    /// The day-7 twins (Artwork/nimbu-mirchi/sheets/nimbu-mirchi-day7-sprite-sheet.png):
    /// generated with a byte-identical alpha channel — verified, all 1.38M
    /// alpha values equal — so the freshness cross-fade can never make a
    /// silhouette breathe.
    static let driedChilies: [NSImage?] = (1...7).map { image("nimbu-chili-\($0)", in: "nimbu-dried") }
    static let driedLemon = image("nimbu-lemon", in: "nimbu-dried")

    /// Point sizes from the measured sheet crops, longest chili normalized
    /// to the drawn garland's 66pt so both versions hang at the same scale;
    /// each chili keeps its own natural aspect (heights vary with how far
    /// the tips sweep).
    static let chiliSizes: [CGSize] = [
        CGSize(width: 65.2, height: 16.2),
        CGSize(width: 66.0, height: 8.2),
        CGSize(width: 55.6, height: 11.3),
        CGSize(width: 57.8, height: 12.1),
        CGSize(width: 42.3, height: 11.3),
        CGSize(width: 56.8, height: 10.1),
        CGSize(width: 59.1, height: 9.0),
    ]
    static let lemonSize = CGSize(width: 44, height: 48.6)
    static let coalSize = CGSize(width: 21, height: 18.8)

    /// Which sprite hangs at which rope station (top to bottom): mixes the
    /// lengths and puts the three big-character chilies — the upswept #1,
    /// the loop-tail #7, the dark hook #4 — in the lower middle where the
    /// garland is densest, like the reference photo's hand-threaded pile.
    static let slotSprite = [1, 4, 2, 6, 0, 3, 5]

    /// Per-station lean (radians, added to the thread's local angle) —
    /// irregular like a hand-threaded garland, but gentle: the first cut
    /// (roughly double these) read as too scattered (Karthik, Aug 7).
    static let slotJitter: [Double] = [0.08, -0.12, 0.05, -0.08, 0.13, -0.05, 0.10]
}

/// Freshness decay (wife's idea, Aug 7): the garland dries out over a week
/// so the fresh-garland ritual visibly renews it. One stored date, zero
/// timers — the wilt is COMPUTED from the wall clock at draw time, so it
/// slides continuously (imperceptible per hour, unmistakable across days;
/// midnight steps would be more code and less organic).
enum GarlandFreshness {
    static let hungAtKey = "garlandHungAt"
    /// Saturday to Saturday: fully dried after seven days, then it just
    /// stays sad until someone hangs a fresh one.
    static let wiltDays = 7.0

    /// Debug override for tuning and GIFs: the age in days the run STARTS
    /// at. A starting condition, not a pin — the fresh-garland ritual
    /// clears it, so the renewal itself can be rehearsed on demand.
    private static var forcedDays: Double? = ProcessInfo.processInfo
        .environment["LUCKYDANGLE_GARLAND_AGE_DAYS"].flatMap(Double.init)

    /// 0 = market fresh, 1 = fully dried.
    static var wilt: Double {
        if let days = forcedDays { return min(max(days / wiltDays, 0), 1) }
        let d = UserDefaults.standard
        guard let hung = d.object(forKey: hungAtKey) as? Date else {
            d.set(Date(), forKey: hungAtKey)  // first hang = fresh from the market
            return 0
        }
        return min(max(Date().timeIntervalSince(hung) / (wiltDays * 86400), 0), 1)
    }

    static func refresh() {
        forcedDays = nil
        UserDefaults.standard.set(Date(), forKey: hungAtKey)
    }
}

/// The drying: a cross-fade between the fresh sprite and its generated
/// day-7 twin (leathery wrinkles, mottled dehydration — real painted decay
/// v1's color-grade couldn't fake; Karthik found the grade too subtle).
/// The fresh layer stays at full opacity with the dried twin fading in
/// over it — with byte-identical silhouettes there's no ghosting, and no
/// alpha dip at the edges mid-fade.
private struct DriedOverlay: View {
    let fresh: NSImage?
    let dried: NSImage?
    let wilt: Double

    var body: some View {
        ZStack {
            if let fresh {
                Image(nsImage: fresh).resizable().interpolation(.high).scaledToFit()
            }
            if wilt > 0, let dried {
                Image(nsImage: dried).resizable().interpolation(.high).scaledToFit()
                    .opacity(wilt)
            }
        }
    }
}

struct SpriteChiliView: View {
    let index: Int
    var wilt = 0.0

    var body: some View {
        DriedOverlay(fresh: NimbuSprites.chilies[index],
                     dried: NimbuSprites.driedChilies[index], wilt: wilt)
            .frame(width: NimbuSprites.chiliSizes[index].width,
                   height: NimbuSprites.chiliSizes[index].height)
    }
}

struct SpriteLemonView: View {
    var wilt = 0.0

    var body: some View {
        DriedOverlay(fresh: NimbuSprites.lemon,
                     dried: NimbuSprites.driedLemon, wilt: wilt)
            .frame(width: NimbuSprites.lemonSize.width, height: NimbuSprites.lemonSize.height)
    }
}

struct SpriteCoalView: View {
    // The coal does not age. It is already coal.
    var body: some View {
        ZStack {
            if let img = NimbuSprites.coal {
                Image(nsImage: img).resizable().interpolation(.high).scaledToFit()
            }
        }
        .frame(width: NimbuSprites.coalSize.width, height: NimbuSprites.coalSize.height)
    }
}

/// Static arrangement for LUCKYDANGLE_PREVIEW_CHARM=nimbu-sprite renders —
/// the sprite twin of GarlandPreview.
struct SpriteGarlandPreview: View {
    static let size = CGSize(width: 120, height: 165)

    var body: some View {
        // Positions derive from the live squish knobs (CharmView.spriteChili*)
        // so this preview always shows the current tuning: the lemon center
        // stands in for the rope end, and each station's fraction converts to
        // its distance up the full-scale rope.
        let ropeLen = Double(RopeModel.count - 1) * RopeModel.segment
        let lemonY = 126.0
        let w = GarlandFreshness.wilt  // honors LUCKYDANGLE_GARLAND_AGE_DAYS
        ZStack {
            ForEach(0..<7, id: \.self) { i in
                SpriteChiliView(index: NimbuSprites.slotSprite[i], wilt: w)
                    .scaleEffect(x: i.isMultiple(of: 2) ? 1 : -1, y: 1)
                    .rotationEffect(.radians(NimbuSprites.slotJitter[i]))
                    .position(x: 60,
                              y: lemonY - (1 - CharmView.spriteChiliSlots[i]) * ropeLen)
            }
            SpriteLemonView(wilt: w).position(x: 60, y: lemonY)
            SpriteCoalView().position(x: 60, y: lemonY + 30)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
