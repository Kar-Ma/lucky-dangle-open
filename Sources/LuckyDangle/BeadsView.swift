import SwiftUI

/// The "quiet stack" threaded above the nazar: two small white beads flanking
/// a larger glass bead that carries a tiny eye — the threading ritual real
/// nazars hang with. Drawn per the charm style guide (light upper-left, hot
/// spot, under-shading, bounce rim-light). Each bead rides its own rope
/// station in CharmView, so the stack sways loose like a real threaded cord.

/// Glossy glass bead in the style-guide idiom; elements scale with the frame
/// so one view serves every plain bead size and palette.
struct GlassBeadView: View {
    let light: Color
    let mid: Color
    let dark: Color
    let rim: Color

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: light, location: 0.0),
                                .init(color: mid, location: 0.55),
                                .init(color: dark, location: 1.0),
                            ],
                            center: UnitPoint(x: 0.37, y: 0.30),
                            startRadius: s * 0.07, endRadius: s * 0.75
                        )
                    )
                // bounce light on the lower rim
                Circle()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.72),
                                .init(color: rim, location: 0.97),
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                Ellipse()
                    .fill(.white.opacity(0.85))
                    .frame(width: s * 0.27, height: s * 0.20)
                    .position(x: s * 0.33, y: s * 0.27)
            }
        }
    }

    static let white = GlassBeadView(
        light: .white,
        mid: Color(red: 0.92, green: 0.92, blue: 0.94),
        dark: Color(red: 0.62, green: 0.63, blue: 0.68),
        rim: .white.opacity(0.35)
    )
    /// Warm gold — a metal accent against the hamsa's deep cobalt enamel.
    static let gold = GlassBeadView(
        light: Color(red: 1.0, green: 0.90, blue: 0.52),
        mid: Color(red: 0.93, green: 0.71, blue: 0.18),
        dark: Color(red: 0.62, green: 0.42, blue: 0.04),
        rim: Color(red: 1.0, green: 0.85, blue: 0.40).opacity(0.45)
    )
    /// Forged iron grey, matched to the horseshoe's hammered metal.
    static let iron = GlassBeadView(
        light: Color(red: 0.80, green: 0.80, blue: 0.84),
        mid: Color(red: 0.46, green: 0.47, blue: 0.51),
        dark: Color(red: 0.15, green: 0.15, blue: 0.18),
        rim: Color(red: 0.75, green: 0.76, blue: 0.82).opacity(0.40)
    )
    /// Lacquer red, matched to the maneki-neko's collar.
    static let evergreen = GlassBeadView(light: Color(red: 0.54, green: 0.86, blue: 0.65),
        mid: Color(red: 0.10, green: 0.50, blue: 0.28), dark: Color(red: 0.03, green: 0.22, blue: 0.13),
        rim: Color.green.opacity(0.4))

    static let lacquerRed = GlassBeadView(
        light: Color(red: 1.0, green: 0.48, blue: 0.40),
        mid: Color(red: 0.83, green: 0.13, blue: 0.10),
        dark: Color(red: 0.42, green: 0.02, blue: 0.04),
        rim: Color(red: 1.0, green: 0.45, blue: 0.35).opacity(0.45)
    )
    /// Faience turquoise, matched to the scarab's glazed body.
    static let faience = GlassBeadView(
        light: Color(red: 0.62, green: 0.94, blue: 0.89),
        mid: Color(red: 0.16, green: 0.65, blue: 0.62),
        dark: Color(red: 0.03, green: 0.31, blue: 0.33),
        rim: Color(red: 0.55, green: 0.95, blue: 0.90).opacity(0.45)
    )
    /// Signature pink, matched to the curator's collar.
    static let rose = GlassBeadView(
        light: Color(red: 1.0, green: 0.62, blue: 0.85),
        mid: Color(red: 0.93, green: 0.25, blue: 0.62),
        dark: Color(red: 0.55, green: 0.06, blue: 0.33),
        rim: Color(red: 1.0, green: 0.55, blue: 0.80).opacity(0.45)
    )
    /// Deep navy, matched to the hamsa's enamel body.
    static let deepBlue = GlassBeadView(
        light: Color(red: 0.42, green: 0.55, blue: 0.88),
        mid: Color(red: 0.16, green: 0.26, blue: 0.58),
        dark: Color(red: 0.04, green: 0.08, blue: 0.28),
        rim: Color(red: 0.50, green: 0.65, blue: 1.0).opacity(0.45)
    )
}

/// Red bead wrapped with turmeric-yellow stripes — the drishti bommai's
/// dressing, echoing the ritual face paint on the mask below it. The
/// stripes follow the sphere's curvature like wound thread.
struct StripedBeadView: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                GlassBeadView(
                    light: Color(red: 0.98, green: 0.45, blue: 0.33),
                    mid: Color(red: 0.80, green: 0.14, blue: 0.09),
                    dark: Color(red: 0.44, green: 0.03, blue: 0.03),
                    rim: Color(red: 1.0, green: 0.45, blue: 0.30).opacity(0.45)
                )
                Path { p in
                    p.move(to: CGPoint(x: 0.10 * s, y: 0.40 * s))
                    p.addQuadCurve(to: CGPoint(x: 0.90 * s, y: 0.40 * s),
                                   control: CGPoint(x: 0.5 * s, y: 0.52 * s))
                }
                .stroke(Color(red: 0.96, green: 0.76, blue: 0.16).opacity(0.85),
                        style: StrokeStyle(lineWidth: 0.11 * s, lineCap: .round))
                Path { p in
                    p.move(to: CGPoint(x: 0.14 * s, y: 0.62 * s))
                    p.addQuadCurve(to: CGPoint(x: 0.86 * s, y: 0.62 * s),
                                   control: CGPoint(x: 0.5 * s, y: 0.76 * s))
                }
                .stroke(Color(red: 0.96, green: 0.76, blue: 0.16).opacity(0.75),
                        style: StrokeStyle(lineWidth: 0.10 * s, lineCap: .round))
            }
        }
    }
}

/// Slightly larger deep-blue glass bead with a tiny eye — a quiet echo of the
/// big nazar hanging below it. Designed at 12pt.
struct EyeBeadView: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color(red: 0.28, green: 0.48, blue: 0.95), location: 0.0),
                            .init(color: Color(red: 0.13, green: 0.25, blue: 0.75), location: 0.55),
                            .init(color: Color(red: 0.04, green: 0.08, blue: 0.42), location: 1.0),
                        ],
                        center: UnitPoint(x: 0.37, y: 0.30),
                        startRadius: 0.5, endRadius: 9
                    )
                )
            Circle().fill(.white).frame(width: 6.6, height: 6.6)
            Circle().fill(Color(red: 0.45, green: 0.80, blue: 0.98))
                .frame(width: 4.2, height: 4.2)
            Circle().fill(Color(red: 0.05, green: 0.05, blue: 0.10))
                .frame(width: 1.9, height: 1.9)
            // bounce light on the lower rim
            Circle()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.75),
                            .init(color: Color(red: 0.55, green: 0.75, blue: 1.0).opacity(0.4), location: 0.97),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                )
            // glassy hot spot, kept off the eye's white ring
            Ellipse()
                .fill(.white.opacity(0.75))
                .frame(width: 2.6, height: 1.8)
                .rotationEffect(.degrees(-30))
                .offset(x: -3.1, y: -3.6)
                .blur(radius: 0.3)
        }
    }
}

/// A steel hex nut threaded on the cord — the horseshoe's small bead, the
/// smith's hardware standing in for glass. Iconic face-on hexagon with the
/// dark threading hole at center (readability over strict physics: a side-on
/// nut is just a band).
struct HexNutView: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                // flat-top hexagon so it sits square on the vertical cord
                Path { p in
                    let c = s / 2
                    let r = s / 2
                    p.move(to: CGPoint(x: c + r * cos(.pi / 6), y: c - r * sin(.pi / 6)))
                    for k in 1..<6 {
                        let a = Double.pi / 6 + Double(k) * .pi / 3
                        p.addLine(to: CGPoint(x: c + r * cos(a), y: c - r * sin(a)))
                    }
                    p.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(red: 0.84, green: 0.85, blue: 0.89), location: 0.0),
                            .init(color: Color(red: 0.56, green: 0.57, blue: 0.62), location: 0.55),
                            .init(color: Color(red: 0.26, green: 0.26, blue: 0.30), location: 1.0),
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                // threading hole, with a hair of catch-light on its lower lip
                Circle()
                    .fill(Color(red: 0.10, green: 0.10, blue: 0.12))
                    .frame(width: s * 0.38, height: s * 0.38)
                Circle()
                    .stroke(Color.white.opacity(0.35), lineWidth: 0.5)
                    .frame(width: s * 0.38, height: s * 0.38)
                    .mask(Rectangle().frame(height: s * 0.14).offset(y: s * 0.16))
            }
        }
    }
}

/// A saddle-leather horse-head bead — the horseshoe's centerpiece. The
/// artwork is a generated master (Artwork/horseshoe/horse-head-leather-bead-master.png):
/// tooled tan leather with steel grommets top and bottom where the cord
/// passes, replacing a drawn chess-knight glyph that never rose above
/// "colored font character" (Karthik's verdict, Aug 7).
struct HorseHeadBeadView: View {
    private static let master: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "horse-head-leather-bead-master",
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
    }
}

/// A tiny twin of the custom dangle's own emoji, threaded as the middle
/// bead — the charm echoing itself in its dressing.
struct EmojiBeadView: View {
    let glyph: String

    var body: some View {
        GeometryReader { geo in
            // fixedSize lets the glyph render at its natural bounds, centered
            // — without it Text clips wide emoji (duck tails, etc.) to the
            // bead frame
            Text(verbatim: glyph)
                .font(.system(size: min(geo.size.width, geo.size.height) * 0.9))
                .fixedSize()
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Static charm + bead stack at the live spacing, for
/// LUCKYDANGLE_PREVIEW_CHARM=nazar|hamsa|drishti renders.
struct DressedCharmPreview: View {
    static let size = CGSize(width: 120, height: 165)

    let content: AnyView
    let small: AnyView
    let big: AnyView
    var raise: CGFloat = 0
    var bigSize: CGFloat = 12
    var contentY: CGFloat = 128
    /// Distance from the content's center up to its hang point (charms hang
    /// from near their tops); the thread ends and the beads stack there.
    var attachOffset: CGFloat = 22.4

    static let nazar = DressedCharmPreview(
        content: AnyView(NazarView()),
        small: AnyView(GlassBeadView.white), big: AnyView(EyeBeadView()))
    static let hamsa = DressedCharmPreview(
        content: AnyView(HamsaView()),
        small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.deepBlue),
        attachOffset: 32.0)

    var body: some View {
        let attachY = contentY - attachOffset
        ZStack {
            TexturedCordSegment(from: CGPoint(x: 60, y: 0),
                                to: CGPoint(x: 60, y: attachY))
            small.frame(width: 7, height: 7).position(x: 60, y: attachY - 34 - raise)
            big.frame(width: bigSize, height: bigSize).position(x: 60, y: attachY - 24 - raise)
            small.frame(width: 7, height: 7).position(x: 60, y: attachY - 15 - raise)
            content.position(x: 60, y: contentY)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
