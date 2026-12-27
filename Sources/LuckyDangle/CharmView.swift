import AppKit
import SwiftUI

/// The full hanging assembly: rope + charm, driven by the verlet rope model.
struct CharmView: View {
    @ObservedObject var model: RopeModel
    /// Visual magnification for miniature displays (gallery cards, the
    /// About curator). Applied OUTSIDE the named coordinate space, so the
    /// physics, gestures, and hit math all stay in model points and SwiftUI
    /// maps events through the transform — the earlier outer scaleEffect on
    /// the AppKit view left visuals and mouse coordinates disagreeing by
    /// the scale factor (unnoticeable at 1.15x, unusable at 3.9x).
    var zoom: CGFloat = 1
    /// Cord stroke width in model points. The zoom transform scales it too,
    /// so heavily zoomed displays (the About curator at 2.9×) pass a smaller
    /// value to keep the cord reading as thread instead of ship rope —
    /// a real cord doesn't thicken with the pendant.
    var cordWidth: CGFloat = 2

    static let charmSize: CGFloat = 64

    var body: some View {
        ZStack(alignment: .topLeading) {
            TexturedCord(path: ropePath, width: cordWidth)

            charmBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(name: "panel")
        .scaleEffect(zoom, anchor: .topLeading)
    }

    @ViewBuilder private var charmBody: some View {
        switch model.charm {
        case .nazar:
            // The quiet stack: white · eye bead · white threaded just above
            // the charm, each on its own rope station so the stack sways loose.
            beadStack(small: AnyView(GlassBeadView.white), big: AnyView(EyeBeadView()))
            hangingCharm(AnyView(NazarView()),
                         size: NazarView.size, attach: Self.nazarAttach)

        case .hamsa:
            // The quiet stack in the pendant's own materials: gold and deep
            // cobalt, matching the enamel body and hammered-gold rim.
            beadStack(small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.deepBlue))
            hangingCharm(AnyView(HamsaView()),
                         size: HamsaView.size, attach: Self.hamsaAttach)

        case .ghanta:
            // Temple brass above lacquer red: quiet dressing that leaves the
            // bell's own metalwork and ringing motion as the focal point.
            beadStack(small: AnyView(GlassBeadView.gold),
                      big: AnyView(GlassBeadView.lacquerRed))
            hangingCharm(AnyView(GhantaView(tick: model.tick)),
                         size: GhantaView.size, attach: Self.ghantaAttach)

        case .drishti:
            // Gold beads around a red bead wound with turmeric stripes,
            // echoing the mask's ritual face paint below.
            beadStack(small: AnyView(GlassBeadView.gold), big: AnyView(StripedBeadView()), raise: 4)
            hangingCharm(AnyView(DrishtiBommaiView(tick: model.tick)),
                         size: DrishtiBommaiView.size, attach: Self.drishtiAttach)

        case .chineseKnot:
            // The dressing reverses the knot's own palette: red silk beads
            // flank one small gold point before the continuous cord begins.
            beadStack(small: AnyView(GlassBeadView.lacquerRed),
                      big: AnyView(GlassBeadView.gold))
            hangingCharm(AnyView(ChineseKnotView(tick: model.tick)),
                         size: ChineseKnotView.size, attach: Self.chineseKnotAttach)

        case .daruma:
            // Gold beads around snow-white: lacquer red carries the charm,
            // the dressing stays quiet like the doll's paper.
            beadStack(small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.white))
            hangingCharm(AnyView(DarumaView()),
                         size: DarumaView.size, attach: Self.darumaAttach)

        case .manekiNeko:
            // Gold beads around lacquer red — the collar's own palette.
            beadStack(small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.lacquerRed), raise: 4)
            hangingCharm(AnyView(ManekiNekoView(tick: model.tick)),
                         size: ManekiNekoView.size, attach: Self.manekiAttach)

        case .horseshoe:
            // The smith's dressing: steel hex nuts flanking a forged
            // horse-head bead — hardware, not glass.
            beadStack(small: AnyView(HexNutView()), big: AnyView(HorseHeadBeadView()), bigSize: 20)
            hangingCharm(AnyView(HorseshoeView()),
                         size: HorseshoeView.size, attach: Self.horseshoeAttach)

        case .scarab:
            // Gold beads around glazed faience — the amulet's own materials.
            beadStack(small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.faience), raise: 4)
            hangingCharm(AnyView(ScarabView(tick: model.tick)),
                         size: ScarabView.size, attach: Self.scarabAttach)

        case .mistletoe:
            hangingCharm(AnyView(MistletoeView(started: model.kissStarted, tick: model.tick)),
                         size: MistletoeView.size, attach: 11 / 84)
        case .snowGlobe:
            beadStack(small: AnyView(GlassBeadView.lacquerRed), big: AnyView(GlassBeadView.white),
                      bigSize: 9, bottom: AnyView(GlassBeadView.evergreen))
            hangingCharm(AnyView(SnowGlobeView(snowfall: model.snowfall, tick: model.tick)),
                         size: SnowGlobeView.size, attach: 5 / 83)

        case .himmeli:
            // Traditionally suspended on plain thread: no ornamental beads.
            // The airy rye-straw geometry is the entire hanging object.
            hangingCharm(AnyView(HimmeliView(tick: model.tick)),
                         size: HimmeliView.size, attach: Self.himmeliAttach)

        case .photoPrint, .locket:
            hangingCharm(AnyView(PhotoCharmView(charm: model.charm, state: model.photoRitual)),
                         size: PhotoGeometry.size, attach: PhotoGeometry.attach)

        case .customEmoji:
            // The dressing echoes the charm: standard whites flanking a
            // tiny twin of the chosen emoji as the middle bead (Karthik's
            // touch). The glyph reads live from defaults, so a new pick in
            // the gallery repaints the hanging charm on the next tick.
            beadStack(small: AnyView(GlassBeadView.white),
                      big: AnyView(EmojiBeadView(glyph: Charm.customGlyph)), bigSize: 14)
            singleEmojiCharm(Charm.customGlyph)

        case .creator:
            // The curator's dressing: gold flanking his signature pink.
            beadStack(small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.rose), raise: 4)
            hangingCharm(AnyView(CreatorCharmView()),
                         size: CreatorCharmView.size, attach: Self.creatorAttach)

        case .nimbuMirchi:
            // The garland: each of the seven stations carries its OWN chili
            // sprite, squished into a hand-threaded pile on the lemon.
            // (The original drawn garland lost the Aug 7 side-by-side and
            // lives in git history + Artwork/nimbu-mirchi/retired-drawn/.)
            // Freshness: computed once per frame here (CharmView re-renders
            // every tick) and passed down as a value, so the sprite views'
            // bodies re-evaluate when it changes — static state alone would
            // be invisible to SwiftUI's diffing (the maneki-arm lesson).
            let w = GarlandFreshness.wilt
            ForEach(0..<7, id: \.self) { j in
                let slot = model.interpolated(at: Self.spriteChiliSlots[j])
                SpriteChiliView(index: NimbuSprites.slotSprite[j], wilt: w)
                    .scaleEffect(x: j.isMultiple(of: 2) ? 1 : -1, y: 1)
                    .rotationEffect(.radians(slot.angle + NimbuSprites.slotJitter[j]))
                    .position(slot.point)
                    .shadow(color: .black.opacity(0.3), radius: 4, y: 3)
            }
            SpriteLemonView(wilt: w)
                .rotationEffect(.radians(model.endAngle))
                .position(model.endPoint)
                .shadow(color: .black.opacity(0.35), radius: 7, y: 4)
                .onContinuousHover { phase in hoverCursor(phase) }
                .gesture(dragGesture)
            SpriteCoalView()
                .rotationEffect(.radians(model.endAngle))
                .position(coalPoint)
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
        }
    }

    /// The sprite garland is a SQUISHED pile (Karthik, Aug 7): chilies
    /// overlap each other and rest on the lemon, hiding the rope at rest —
    /// the thread should only show through when the garland stretches.
    /// Tune the squish with these two numbers. Both are fractions of the
    /// rope, which runs 0 (screen top) → 1 (rope end, the lemon's center):
    /// - bottom: where the LOWEST chili sits. Bigger = lower. Landmarks:
    ///   0.885 = the lemon's top edge, 1.0 = its center.
    /// - spacing: gap between neighbors; ×170px rope ≈ px (0.030 ≈ 5px).
    ///   Bigger = looser pile with rope showing, smaller = tighter crush.
    private static let spriteChiliBottom = 0.85
    private static let spriteChiliSpacing = 0.04
    static var spriteChiliSlots: [Double] {
        (0..<7).map { spriteChiliBottom - Double(6 - $0) * spriteChiliSpacing }
    }

    /// Charms hang from a point near their TOP (you don't hang a mask by
    /// its middle): the rope end is the attachment, the charm body swings
    /// below it, pivoting there. These are the attach fractions of each
    /// charm's frame height.
    static let emojiAttach: CGFloat = 0.15
    static let nazarAttach: CGFloat = 0.15
    static let drishtiAttach: CGFloat = 0.13
    static let darumaAttach: CGFloat = 0.14
    /// The hamsa hangs by its bail: hole centroid measured at y 0.119 of the
    /// master (scratch flood-fill scan, Aug 7), rounded to the frame.
    static let hamsaAttach: CGFloat = 0.12
    /// The Ghanta hangs by its crown ring — the rope ends at the top of
    /// the drawn hitch loop that wraps the crown's bar (GhantaView), just
    /// above the measured hole-top edge (y 0.111).
    static let ghantaAttach: CGFloat = 0.073
    /// The Páncháng jié's cord ends inside the drawn bound join at the
    /// silk loop's apex (ChineseKnotView) — the rope tip hides under the
    /// wraps, which also cover the apex through the cinch's 3.8px dip.
    static let chineseKnotAttach: CGFloat = 0.045
    /// The cat hangs by the crown of its head, measured at y 0.112, plus a
    /// small inset so the cord reads as tied through, not resting on top.
    static let manekiAttach: CGFloat = 0.13
    /// The curator hangs by his brass bail: hole centroid (511, 121) → y 0.09.
    static let creatorAttach: CGFloat = 0.09
    /// The scarab hangs by its gold bail — the rope ends at the top of the
    /// drawn hitch loop wrapping the bail's bar (ScarabView), just above
    /// the measured hole-top edge (y 0.201; hole centroid y 0.233).
    static let scarabAttach: CGFloat = 0.184
    /// The thread meets the top straw apex directly; no separate bail or bead.
    static let himmeliAttach: CGFloat = 0.05
    /// The horseshoe hangs by its yoke ring — the rope ends at the top of
    /// the drawn cord loop that wraps the ring's bar (HorseshoeView), just
    /// above the measured hole centroid (y 0.182).
    static let horseshoeAttach: CGFloat = 0.12

    /// Distance from the rope end down to a charm's visual center — the
    /// click-through hit test and cursor logic center on this. The values
    /// live on Charm (as data) so RopeModel can lift the anchor by the same
    /// amount; the attach fractions above must stay in sync with them.
    static func hangOffset(for charm: Charm) -> CGFloat {
        CGFloat(charm.hangOffset)
    }

    /// Positions a charm so its attach point sits exactly on the rope end
    /// and the body pivots around it as the rope swings.
    private func hangingCharm(_ content: AnyView, size: CGSize, attach: CGFloat) -> some View {
        content
            .rotationEffect(.radians(model.endAngle), anchor: UnitPoint(x: 0.5, y: attach))
            .position(x: model.endPoint.x,
                      y: model.endPoint.y + size.height * (0.5 - attach))
            .shadow(color: .black.opacity(0.35), radius: 7, y: 4)
            .onContinuousHover { phase in hoverCursor(phase) }
            .gesture(dragGesture)
    }

    /// Open-hand cursor over the charm, driven from SwiftUI's hover pipeline —
    /// the same channel as the (working) drag gesture. The AppKit tracking-area
    /// path proved unreliable on the non-activating panel.
    private func hoverCursor(_ phase: HoverPhase) {
        guard !model.isDragging else { return }
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_CURSOR_DEBUG"] != nil {
            NSLog("LDCUR hover %@", String(describing: phase))
        }
        switch phase {
        case .active: NSCursor.openHand.set()
        case .ended: NSCursor.arrow.set()
        }
    }

    /// Bead stations, as distances (px) above the rope end — absolute, not
    /// fractions, so the stack clears the fixed-size emoji even on the
    /// gallery miniatures' shorter ropes. The rope end is the charm's TOP
    /// attachment now, so the stack sits just above the charm.
    private static let beadStations: [(d: Double, big: Bool)] = [
        (34, false), (24, true), (15, false),
    ]

    /// The quiet stack: small · big · small beads riding their own rope
    /// stations, so the dressing sways loose like a real threaded cord.
    /// `raise` lifts the whole stack for charms taller than the emoji frame;
    /// `bigSize` lets shaped centerpieces (the horse head) breathe past 12pt.
    private func beadStack(small: AnyView, big: AnyView, raise: Double = 0,
                           bigSize: CGFloat = 12, bottom: AnyView? = nil) -> some View {
        ForEach(0..<Self.beadStations.count, id: \.self) { j in
            let station = Self.beadStations[j]
            let slot = model.interpolated(at: 1 - (station.d + raise) / model.restLength)
            Group {
                if station.big {
                    big.frame(width: bigSize, height: bigSize)
                } else {
                    (j == 2 ? bottom ?? small : small).frame(width: 7, height: 7)
                }
            }
            .rotationEffect(.radians(slot.angle))
            .position(slot.point)
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
        }
    }

    /// The coal hangs just past the lemon, continuing the thread's direction.
    private var coalPoint: CGPoint {
        let a = model.endAngle
        return CGPoint(
            x: model.endPoint.x + 28 * sin(a),
            y: model.endPoint.y + 28 * cos(a)
        )
    }

    private func singleEmojiCharm(_ emoji: String) -> some View {
        hangingCharm(
            AnyView(EmojiOnCord(emoji: emoji)),
            size: CGSize(width: Self.charmSize, height: Self.charmSize),
            attach: Self.emojiAttach
        )
    }

    /// Smoothed through the rope points: quadratic curves to segment midpoints,
    /// same rendering trick as the portfolio cord.
    private var ropePath: Path {
        Path { p in
            let pts = model.points
            // Leader: the cord continues 40px past the anchor, off-screen, so
            // when the undangle dip lowers the anchor below the bezel the cord
            // still reads as attached above the screen instead of ending mid-air.
            p.move(to: CGPoint(x: pts[0].x, y: pts[0].y - 40))
            p.addLine(to: CGPoint(x: pts[0].x, y: pts[0].y))
            for i in 1..<(pts.count - 1) {
                let mid = CGPoint(
                    x: (pts[i].x + pts[i + 1].x) / 2,
                    y: (pts[i].y + pts[i + 1].y) / 2
                )
                p.addQuadCurve(to: mid, control: CGPoint(x: pts[i].x, y: pts[i].y))
            }
            p.addLine(to: model.endPoint)
        }
    }

    @State private var photoDragOrigin: CGPoint?
    @State private var photoGrabOffset = CGSize.zero
    @State private var photoTravel: CGFloat = 0

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("panel"))
            .onChanged { value in
                NSCursor.closedHand.set()  // holding the charm
                if model.charm.isPhotoCharm {
                    if photoDragOrigin == nil {
                        guard model.photoHit(value.startLocation) else { return }
                        photoDragOrigin = value.startLocation; photoTravel = 0
                        let a = model.endAngle, off = model.charm.hangOffset
                        photoGrabOffset = CGSize(width: value.startLocation.x - model.endPoint.x - off * sin(a),
                                                 height: value.startLocation.y - model.endPoint.y - off * cos(a))
                    }
                    photoTravel = max(photoTravel, hypot(value.translation.width, value.translation.height))
                    if photoTravel >= 6 {
                        model.dragMoved(to: CGPoint(x: value.location.x - photoGrabOffset.width, y: value.location.y - photoGrabOffset.height))
                    }
                } else { model.dragMoved(to: value.location) }
            }
            .onEnded { _ in
                NSCursor.openHand.set()
                model.dragEnded()
                if model.charm.isPhotoCharm && photoDragOrigin != nil && photoTravel < 6 {
                    model.photoRitual.perform(model.charm)
                }
                photoDragOrigin = nil; photoTravel = 0
            }
    }
}

/// A charm rendered from Apple Color Emoji — the exact iOS emoji artwork and
/// gloss, and the same style users' own hung emoji will have.
struct EmojiCharm: View {
    let emoji: String

    var body: some View {
        Text(verbatim: emoji)
            .font(.system(size: 58))
    }
}

/// An emoji with the cord continuing BEHIND it down to its center — the
/// rope ends at the attach point near the frame top, but many glyphs
/// (ducks) don't reach that high, and a charm below a stopped cord reads
/// as floating. Threaded through, it reads as hung (the cord vanishes
/// behind the glyph's body).
struct EmojiOnCord: View {
    let emoji: String

    var body: some View {
        let size = CharmView.charmSize
        let top = size * CharmView.emojiAttach
        let bottom = size * 0.5 + 6  // a little past center, buried in the glyph
        ZStack {
            TexturedCordSegment(from: CGPoint(x: size / 2, y: top),
                                to: CGPoint(x: size / 2, y: bottom))
            EmojiCharm(emoji: emoji)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
    }
}
