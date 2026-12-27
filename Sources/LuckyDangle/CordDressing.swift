import SwiftUI

/// The cord as a material instead of a plotted line, plus the two ways a
/// cord may END. One vocabulary, shared by every cord drawing in the app
/// (the live rope, the preview thread, the emoji pass-through):
///
/// - `TexturedCord`: three strokes on one path — dark umber rim, warm
///   ochre core, intermittent golden flecks — so the 2px line reads as
///   twisted thread without changing its thickness or the physics.
/// - `CordTipView`: the cord's end at a hard metal bail — the cord runs
///   in FRONT of the bar and dips into the opening with a rounded tip,
///   so it reads as looped around (Karthik's fix; the drawn-ellipse
///   hitch read as an extra ring and was retired).
/// - `CordBindingView`: the bound join seizing the cord onto a textile
///   loop (the Páncháng jié's silk), where metal would ring false.
enum CordStyle {
    /// Dark umber rim: the full-width under-stroke. The narrower core
    /// covers its middle, leaving a whisker of shadow along each edge so
    /// the cord reads as a cylinder instead of a flat line.
    static let edge = Color(red: 0.38, green: 0.27, blue: 0.12)
    /// Warm ochre core, keeping the old cord's top-lit vertical fade.
    static let coreTop = Color(red: 0.68, green: 0.53, blue: 0.30)
    static let coreBottom = Color(red: 0.54, green: 0.40, blue: 0.20)
    /// Sparse golden glints suggesting twisted fibre. Kept faint: the
    /// texture should register as material at a glance, not as pattern
    /// (the busier slub-and-fleck weave read as noise after a day of
    /// living with it — Karthik, Aug 20).
    static let fleck = Color(red: 0.88, green: 0.74, blue: 0.48).opacity(0.45)

    static var coreGradient: LinearGradient {
        LinearGradient(colors: [coreTop, coreBottom],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// A cord path drawn as material: rim + core + a few faint flecks. The
/// rim-under-core pair does the real work (a cylinder, not a flat line);
/// the single sparse dash layer adds just enough fibre to not read as
/// plastic. The dash phase is anchored at the path START (the rope
/// begins at the screen-top leader), so length changes from stretch play
/// out at the free end instead of making the whole cord shimmer while it
/// swings. The uneven dash period keeps the glints from beating visibly.
struct TexturedCord: View {
    let path: Path
    var width: CGFloat = 2

    var body: some View {
        ZStack {
            path.stroke(
                CordStyle.edge,
                style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            path.stroke(
                CordStyle.coreGradient,
                style: StrokeStyle(lineWidth: width * 0.6, lineCap: .round, lineJoin: .round))
            path.stroke(
                CordStyle.fleck,
                style: StrokeStyle(lineWidth: width * 0.38, lineCap: .round,
                                   dash: [width * 1.0, width * 3.2,
                                          width * 0.8, width * 4.6]))
        }
    }
}

/// A straight vertical run of textured cord, for the static places that
/// used to draw a plain 2px rectangle (previews, the emoji pass-through).
struct TexturedCordSegment: View {
    var from: CGPoint
    var to: CGPoint
    var width: CGFloat = 2

    var body: some View {
        TexturedCord(path: Path { p in
            p.move(to: from)
            p.addLine(to: to)
        }, width: width)
    }
}

/// The cord's end at a hard bail: the cord itself continues in FRONT of
/// the bail's top bar and dips into the opening, ending in a rounded tip
/// with a soft contact shadow onto the metal behind — so it reads as the
/// cord looping around the bar and vanishing behind it. Drawn in the
/// CHARM's frame so it swings with the artwork; the rope from CharmView
/// hands off at this segment's top, so the attach fraction for such a
/// charm sits just above the bar, not at the hole centroid.
struct CordTipView: View {
    /// Just above the bar, where the panel-space rope hands off (overlap
    /// the rope end slightly so the seam never shows).
    var from: CGPoint
    /// Inside the opening — where the rounded tip stops.
    var to: CGPoint
    var width: CGFloat = 2

    var body: some View {
        TexturedCordSegment(from: from, to: to, width: width)
            .shadow(color: .black.opacity(0.45), radius: 1.0, y: 1.0)
    }
}

/// The bound join: a few tiny wraps seizing the brown cord onto a charm's
/// own woven loop, for textile bails where metal hardware would undermine
/// the material (a continuous silk knot is not a keychain). Colors come
/// from the charm so the binding reads as its thread, not ours.
struct CordBindingView: View {
    /// Centre of the wrap stack in the charm's frame.
    var center: CGPoint
    /// Alternating turn colors, top to bottom, darkest first.
    var turns: [Color]
    var wrapWidth: CGFloat = 4.6
    var wrapHeight: CGFloat = 1.7
    var spacing: CGFloat = 0.3

    var body: some View {
        let step = wrapHeight + spacing
        let top = center.y - step * CGFloat(turns.count - 1) / 2
        ZStack {
            ForEach(0..<turns.count, id: \.self) { i in
                Capsule()
                    .fill(turns[i])
                    .frame(width: wrapWidth, height: wrapHeight)
                    .position(x: center.x, y: top + CGFloat(i) * step)
            }
        }
    }
}
