import SwiftUI

struct MistletoeView: View {
    static let size = CGSize(width: 64, height: 84)
    private static let art = AppResources.bundle.url(forResource: "mistletoe", withExtension: "png").flatMap(NSImage.init(contentsOf:))
    var started = -Double.infinity
    var tick = 0
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let t = ProcessInfo.processInfo.systemUptime - started
        let u = (t - 0.27) / 1.8
        ZStack(alignment: .topLeading) {
            if let art = Self.art { Image(nsImage: art).resizable().scaledToFit()
                .rotationEffect(.degrees(!reduce && t < 2.4 ? 2 * sin(8*t) * exp(-1.8*t) : 0), anchor: .top) }
            if u > 0 && u < 1 {
                Canvas { context, _ in
                    var lips = Path()
                    lips.move(to: CGPoint(x: 0,y: 4))
                    lips.addQuadCurve(to: CGPoint(x: 6,y: 2), control: CGPoint(x: 5,y: -1))
                    lips.addQuadCurve(to: CGPoint(x: 14,y: 3), control: CGPoint(x: 8,y: -1))
                    lips.addQuadCurve(to: CGPoint(x: 0,y: 4), control: CGPoint(x: 8,y: 5))
                    lips.move(to: CGPoint(x: 1,y: 5))
                    lips.addQuadCurve(to: CGPoint(x: 13,y: 4.5), control: CGPoint(x: 7,y: 6))
                    lips.addQuadCurve(to: CGPoint(x: 1,y: 5), control: CGPoint(x: 7,y: 12))
                    context.fill(lips, with: .color(Color(red: 0.72, green: 0.14, blue: 0.30)))
                }.frame(width: 14,height: 10)
                    .rotationEffect(.degrees(-12))
                    .opacity(min(1,u/0.13,(1-u)/0.25))
                    .position(x: reduce ? 57 : 32+35*sin(u*1.9), y: reduce ? 16 : 70-85*u)
            }
        }.frame(width: 64,height: 84)
    }
}
