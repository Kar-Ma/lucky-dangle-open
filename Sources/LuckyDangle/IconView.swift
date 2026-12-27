import SwiftUI

/// The original hand-drawn glassy nazar in the Apple-emoji idiom. It remains
/// here for the Product Hunt launch renderer; the shipped app icon now uses
/// the approved cross-platform raster master below.
struct GlassNazarView: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            ZStack {
                // deep blue glass disc
                Circle()
                    .fill(RadialGradient(
                        colors: [
                            Color(red: 0.16, green: 0.36, blue: 0.86),
                            Color(red: 0.07, green: 0.18, blue: 0.60),
                            Color(red: 0.03, green: 0.09, blue: 0.38),
                        ],
                        center: .init(x: 0.38, y: 0.32),
                        startRadius: s * 0.05, endRadius: s * 0.62
                    ))
                // under-shading at the bottom rim
                Circle()
                    .stroke(Color.black.opacity(0.25), lineWidth: s * 0.02)
                    .blur(radius: s * 0.02)
                    .offset(y: s * 0.012)
                // white ring
                Circle()
                    .fill(RadialGradient(
                        colors: [.white, Color(red: 0.85, green: 0.90, blue: 0.97)],
                        center: .init(x: 0.40, y: 0.35),
                        startRadius: 0, endRadius: s * 0.35
                    ))
                    .scaleEffect(0.60)
                // light-blue iris
                Circle()
                    .fill(RadialGradient(
                        colors: [
                            Color(red: 0.55, green: 0.82, blue: 0.98),
                            Color(red: 0.25, green: 0.62, blue: 0.93),
                        ],
                        center: .init(x: 0.40, y: 0.35),
                        startRadius: 0, endRadius: s * 0.22
                    ))
                    .scaleEffect(0.38)
                // pupil
                Circle()
                    .fill(Color(red: 0.04, green: 0.07, blue: 0.22))
                    .scaleEffect(0.17)
                // specular highlight, upper left — soft, inside the glass
                Ellipse()
                    .fill(Color.white.opacity(0.55))
                    .frame(width: s * 0.22, height: s * 0.12)
                    .rotationEffect(.degrees(-30))
                    .offset(x: -s * 0.22, y: -s * 0.30)
                    .blur(radius: s * 0.03)
            }
        }
    }
}

/// The full 1024×1024 app icon (v5, Aug 25): a single polished cobalt Nazar
/// stone reshaped into a soft squircle. The owned raster keeps the same eye
/// language as the cross-platform charm while reading cleanly on macOS,
/// Windows and the website. Its transparent canvas already contains the
/// platform-safe breathing room, so render it without another mask or frame.
struct AppIconView: View {
    static let canvas: CGFloat = 1024

    private static let master: NSImage = {
        guard let url = AppResources.bundle.url(
            forResource: "app-icon-master",
            withExtension: "png"
        ), let image = NSImage(contentsOf: url) else {
            preconditionFailure("Missing app-icon-master.png")
        }
        return image
    }()

    var body: some View {
        Image(nsImage: Self.master)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: Self.canvas, height: Self.canvas)
    }
}

/// Square Product Hunt thumbnail master: the shipped Nazar artwork on a
/// deeper cobalt field, with the background held still while the hanging
/// assembly pivots from the top edge. `angleDegrees` is exposed only so the
/// launch-asset renderer can produce a faithful frame sequence.
struct ProductHuntIconView: View {
    static let canvas: CGFloat = 720
    let angleDegrees: Double

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color(red: 0.78, green: 0.87, blue: 0.94))

            // Almost-flat painted-wall grain. The marks are deterministic,
            // extremely low contrast and stationary across animation frames;
            // they stop the pale field feeling synthetic without competing
            // with the glass Nazar.
            Canvas { context, size in
                var state: UInt64 = 0x4C55434B5944414E
                func randomUnit() -> Double {
                    state = state &* 6364136223846793005 &+ 1442695040888963407
                    return Double(state >> 11) / Double(1 << 53)
                }

                for index in 0..<140 {
                    let x = randomUnit() * size.width
                    let y = randomUnit() * size.height
                    let length = 3 + randomUnit() * 11
                    let rise = (randomUnit() - 0.5) * 2
                    var stroke = Path()
                    stroke.move(to: CGPoint(x: x, y: y))
                    stroke.addLine(to: CGPoint(x: x + length, y: y + rise))
                    context.stroke(
                        stroke,
                        with: .color(index.isMultiple(of: 3)
                            ? Color(red: 0.35, green: 0.53, blue: 0.66).opacity(0.012)
                            : Color.white.opacity(0.028)),
                        lineWidth: 0.55
                    )
                }
            }

            NazarThreadAndCharm(angleDegrees: angleDegrees)
                .frame(width: 824, height: 824)
                .scaleEffect(0.84, anchor: .top)
                .frame(width: Self.canvas, height: Self.canvas, alignment: .top)
        }
        .frame(width: Self.canvas, height: Self.canvas)
        .clipped()
    }
}

/// Thread + quiet bead stack + glassy nazar at icon scale (~8× the live
/// charm), rotated a few degrees about the thread's anchor — mid-swing,
/// the way the charm actually lives on screen. Layout mirrors the live
/// stack: beads hug the charm's attach point, bare thread above.
private struct NazarThreadAndCharm: View {
    var angleDegrees: Double = 7
    private let attachY: CGFloat = 272   // thread end = top of the disc
    private let disc: CGFloat = 460

    var body: some View {
        ZStack(alignment: .top) {
            // 40px leader above the frame so the swing never shows a rope end
            Rectangle()
                .fill(LinearGradient(
                    colors: [
                        Color(red: 0.72, green: 0.58, blue: 0.35),
                        Color(red: 0.55, green: 0.42, blue: 0.22),
                    ],
                    startPoint: .top, endPoint: .bottom
                ))
                .frame(width: 14, height: attachY + 40)
                .offset(y: -40)
            // the quiet stack at the live charm's geometry ×8: beads 7/12/7pt
            // at stations 34/24/15px above the attach point — snug, slightly
            // overlapping like threaded beads; the top one half-crops at the
            // squircle edge (hanging from above). EyeBeadView draws its
            // detail in fixed px at its 12px design size — frame it there
            // FIRST, then scale, or the disc outgrows the eye.
            GlassBeadView.white
                .frame(width: 56, height: 56)
                .offset(y: -28)
            EyeBeadView()
                .frame(width: 12, height: 12)
                .scaleEffect(8.0)
                .frame(width: 96, height: 96)
                .offset(y: 32)
            GlassBeadView.white
                .frame(width: 56, height: 56)
                .offset(y: 124)
            GlassNazarView()
                .frame(width: disc, height: disc)
                .shadow(color: .black.opacity(0.25), radius: 26, y: 20)
                .offset(y: attachY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // mid-swing: the whole hung assembly pivots at the thread anchor
        .rotationEffect(.degrees(angleDegrees), anchor: .init(x: 0.5, y: 0))
    }
}
