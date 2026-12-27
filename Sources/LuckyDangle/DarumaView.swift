import SwiftUI

/// The daruma — the Japanese wishing doll that turns a goal into a ritual:
/// paint one eye when the wish is made, the second when it comes true.
/// The artwork is a generated 1024px master (Artwork/daruma/daruma-blank-master.png,
/// provenance in Artwork/daruma/iterations/CODEX-GENERATION-NOTES.md) after
/// nine drawn iterations plateaued — the master ships with BOTH eyes blank
/// and the app paints vector pupils over it, so one asset serves all three
/// ritual states. Eye state lives in UserDefaults (`darumaEyes`).
struct DarumaView: View {
    static let size = CGSize(width: 64, height: 64)

    /// 0 = both eyes blank, 1 = left eye painted (wish made),
    /// 2 = both painted (wish granted).
    @AppStorage("darumaEyes") private var eyesPainted = 0

    private static let master: NSImage? = {
        guard let url = AppResources.bundle.url(forResource: "daruma-blank-master",
                                          withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    /// Eye-disc centers and pupil size, calibrated to the master (fractions
    /// of the 1024px canvas, applied to the 64pt frame).
    // Measured by flood-filling each blank disc's white interior and taking
    // its bounds (ray-verified: both discs are 81px circles at the same
    // height). Chroma-based ring estimates were wrong — the orange around
    // the eyes is asymmetric decoration, not a clean ring.
    private static let leftEye = CGPoint(x: 0.3433, y: 0.3584)
    private static let rightEye = CGPoint(x: 0.6509, y: 0.3584)
    private static let pupilSize: CGFloat = 0.115  // fraction of canvas width

    var body: some View {
        ZStack {
            if let master = Self.master {
                Image(nsImage: master)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
            if eyesPainted >= 1 { pupil.position(point(Self.leftEye)) }
            if eyesPainted >= 2 { pupil.position(point(Self.rightEye)) }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private func point(_ f: CGPoint) -> CGPoint {
        CGPoint(x: f.x * Self.size.width, y: f.y * Self.size.height)
    }

    /// Sumi-ink pupil, painted the way the ritual paints it.
    private var pupil: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.09, green: 0.08, blue: 0.09))
            Circle()
                .fill(.white.opacity(0.85))
                .frame(width: Self.pupilSize * Self.size.width * 0.24,
                       height: Self.pupilSize * Self.size.width * 0.24)
                .offset(x: -Self.pupilSize * Self.size.width * 0.18,
                        y: -Self.pupilSize * Self.size.width * 0.2)
        }
        .frame(width: Self.pupilSize * Self.size.width,
               height: Self.pupilSize * Self.size.width)
    }
}
