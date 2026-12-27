import SwiftUI

/// The DMG install window's background (Aug 11): the first thing a buyer
/// sees, so it speaks the house language — the icon's white-blue ground, a
/// small glass nazar hanging in the corner, and the drag hint drawn as a
/// SAGGING GOLDEN CORD from the app to Applications (a hanging thread, not
/// a clip-art arrow). Rendered by LUCKYDANGLE_RENDER_DMGBG (1x + 2x), packed
/// into Packaging/dmg-background.tiff by scripts/make-dmg-background.sh,
/// laid out by scripts/build-dmg.sh. Finder icon centers: (165, 190) and
/// (495, 190) at 100pt — keep the cord's endpoints clear of them.
struct DMGBackgroundView: View {
    static let size = CGSize(width: 660, height: 400)

    var body: some View {
        ZStack {
            // the icon's ground, stretched to the window
            LinearGradient(
                colors: [
                    .white,
                    Color(red: 0.95, green: 0.97, blue: 0.99),
                    Color(red: 0.89, green: 0.93, blue: 0.97),
                ],
                startPoint: .top, endPoint: .bottom
            )

            // a small nazar on its thread, top-right corner, mid-swing —
            // the museum's stamp on the shipping crate
            CornerNazar()
                .offset(x: 250, y: -200 + 61)

            // the drag hint: a cord that sags like everything else in this
            // app hangs, tip pointing into Applications
            CordArrow()

            // one line, museum voice
            Text("Dangle it into Applications")
                .font(.system(size: 17, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.11, green: 0.14, blue: 0.25))
                .offset(y: 130)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

/// Thread + glassy nazar at pendant scale, swinging gently at 7° like the
/// app icon.
private struct CornerNazar: View {
    var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(
                    colors: [
                        Color(red: 0.72, green: 0.58, blue: 0.35),
                        Color(red: 0.55, green: 0.42, blue: 0.22),
                    ],
                    startPoint: .top, endPoint: .bottom
                ))
                .frame(width: 2, height: 62)
            GlassNazarView()
                .frame(width: 44, height: 44)
                .shadow(color: .black.opacity(0.20), radius: 5, y: 3)
                .offset(y: 60)
        }
        .frame(width: 60, height: 122, alignment: .top)
        .rotationEffect(.degrees(7), anchor: .init(x: 0.5, y: 0))
    }
}

/// The drag arrow as a hanging cord: a shallow catenary between the two
/// icon wells, gold like every thread in the app, with a small arrowhead
/// tucked at the Applications end.
private struct CordArrow: View {
    var body: some View {
        let gold = LinearGradient(
            colors: [
                Color(red: 0.72, green: 0.58, blue: 0.35),
                Color(red: 0.55, green: 0.42, blue: 0.22),
            ],
            startPoint: .leading, endPoint: .trailing
        )
        ZStack {
            // the sag: from beside the app icon across to Applications
            Path { p in
                p.move(to: CGPoint(x: 243, y: 196))
                p.addQuadCurve(to: CGPoint(x: 412, y: 196),
                               control: CGPoint(x: 327, y: 252))
            }
            .stroke(gold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

            // arrowhead: open barbs off the cord's arrival direction
            Path { p in
                p.move(to: CGPoint(x: 399, y: 203))
                p.addLine(to: CGPoint(x: 412, y: 196))
                p.addLine(to: CGPoint(x: 404, y: 209))
            }
            .stroke(gold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round,
                                             lineJoin: .round))
        }
    }
}
