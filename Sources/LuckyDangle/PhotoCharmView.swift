import SwiftUI
import AppKit

/// One state per rope/editor. A gallery ritual never reveals the desktop photo.
final class PhotoRitualState: ObservableObject {
    @Published var opened = false
    @Published var animating = false
    private var from = 0.0
    private var started = Date.distantPast
    private var duration = 0.0
    private var finish: DispatchWorkItem?
    private(set) var flutterStart = Date.distantPast
    var onChange: (() -> Void)?
    func angle(at date: Date = Date()) -> Double {
        guard duration > 0 else { return opened ? 145 : 0 }
        let t = min(1, max(0, date.timeIntervalSince(started) / duration))
        return from + ((opened ? 145 : 0) - from) * t * t * (3 - 2 * t)
    }
    private(set) var printIndex = 0
    private var previousPrint = 0
    private var swapStarted = Date.distantPast
    func printPose(at date: Date = Date()) -> (index: Int, x: Double, y: Double, angle: Double, scale: Double, opacity: Double, lift: Double) {
        let t = date.timeIntervalSince(swapStarted) / 1.05
        guard t >= 0, t < 1 else { return (printIndex, 0, 0, 0, 1, 1, 0) }
        let outgoing = t < 0.5
        let u = min(1, max(0, outgoing ? (t - 0.10) / 0.34 : (0.90 - t) / 0.38))
        let amount = u * u * (3 - 2 * u)
        let sign = outgoing ? -1.0 : 1.0
        let lift = min(1, t / 0.1, (1 - t) / 0.1)
        return (outgoing ? previousPrint : printIndex, sign * 29 * amount, -12 * amount, sign * 0.16 * amount, 1 - 0.15 * amount, 1 - amount, lift)
    }
    func perform(_ charm: Charm, photoCount: Int? = nil, reducedMotion: Bool? = nil) {
        if charm == .photoPrint && Date().timeIntervalSince(swapStarted) < 1.05 { return }
        finish?.cancel()
        let reduce = reducedMotion ?? NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if charm == .locket {
            from = angle()
            opened.toggle(); started = Date()
            duration = reduce ? 0 : (opened ? 0.65 : 0.45) * abs((opened ? 145 : 0) - from) / 145
        } else {
            previousPrint = printIndex
            printIndex = (printIndex + 1) % max(1, photoCount ?? PhotoCharmStore.shared.printRecords.count)
            swapStarted = reduce ? .distantPast : Date(); duration = reduce ? 0 : 1.05
        }
        animating = duration > 0
        let work = DispatchWorkItem { [weak self] in self?.animating = false }
        finish = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
        onChange?()
    }
    func close() {
        finish?.cancel(); duration = 0; from = 0; opened = false; animating = false
        flutterStart = .distantPast; swapStarted = .distantPast; onChange?()
    }
}

struct PhotoHeart: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        p.move(to: pt(0.5, 0.14))
        p.addCurve(to: pt(0, 0.35), control1: pt(0.23, -0.16), control2: pt(0, 0.02))
        p.addCurve(to: pt(0.5, 1), control1: pt(0, 0.64), control2: pt(0.30, 0.88))
        p.addCurve(to: pt(1, 0.35), control1: pt(0.70, 0.88), control2: pt(1, 0.64))
        p.addCurve(to: pt(0.5, 0.14), control1: pt(1, 0.02), control2: pt(0.77, -0.16))
        p.closeSubpath(); return p
    }
}

extension LocketDesign {
    var bodyRect: CGRect {
        switch self {
        case .heart: return CGRect(x: 74, y: 21, width: 74, height: 67)
        case .oval: return CGRect(x: 87, y: 21.5, width: 50, height: 67.5)
        case .rectangle: return CGRect(x: 86.5, y: 24, width: 51, height: 64.5)
        }
    }
    var aperture: CGRect {
        self == .heart ? CGRect(x: 79, y: 26, width: 64, height: 56) : bodyRect.insetBy(dx: 4, dy: 4)
    }
    var pivot: CGFloat { self == .heart ? 76.5 : bodyRect.minX + 0.5 }
    var hingeY: CGFloat { self == .heart ? 40.5 : bodyRect.midY - 6 }
    var previewOffset: CGFloat {
        let left = pivot + (bodyRect.maxX - pivot) * cos(145 * .pi / 180)
        return (112 - (left + bodyRect.maxX) / 2) * 2
    }
    var lidResource: String { self == .heart ? "locket-lid" : "locket-\(rawValue)-lid" }
    var shellResource: String { self == .heart ? "locket-master" : "locket-\(rawValue)-shell" }
    func path(in rect: CGRect) -> Path {
        switch self {
        case .heart: return PhotoHeart().path(in: rect)
        case .oval: return Path(ellipseIn: rect)
        case .rectangle:
            let cut = rect.width * 0.18
            var p = Path()
            p.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
            for point in [CGPoint(x: rect.maxX - cut, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY + cut),
                          CGPoint(x: rect.maxX, y: rect.maxY - cut), CGPoint(x: rect.maxX - cut, y: rect.maxY),
                          CGPoint(x: rect.minX + cut, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY - cut),
                          CGPoint(x: rect.minX, y: rect.minY + cut)] { p.addLine(to: point) }
            p.closeSubpath(); return p
        }
    }
}

enum PhotoGeometry {
    static let size = CGSize(width: 224, height: 120)
    static let attach = 9.0 / 120
    static let body = CGRect(x: 74, y: 21, width: 74, height: 67)
    static let hingePivot = 76.5
    static let aperture = CGRect(x: 79, y: 26, width: 64, height: 56)
    static func hit(_ p: CGPoint, charm: Charm, state: PhotoRitualState, design: LocketDesign = .heart) -> Bool {
        if charm == .photoPrint {
            return CGRect(x: 69, y: 17, width: 86, height: 104).contains(p) || CGRect(x: 105, y: 0, width: 14, height: 29).contains(p)
        }
        let body = design.bodyRect, hingePivot = design.pivot
        if design.path(in: body.insetBy(dx: -4, dy: -4)).contains(p) || CGRect(x: 104, y: 4, width: 16, height: 22).contains(p) { return true }
        let c = cos(state.angle() * .pi / 180)
        guard abs(c) > 0.04 else { return abs(p.x - hingePivot) < 5 && (35...64).contains(p.y) }
        let pivot = hingePivot
        let q = CGPoint(x: pivot + (p.x - pivot) / c, y: p.y)
        return design.path(in: body.insetBy(dx: -3, dy: -3)).contains(q)
    }
}

struct PhotoCharmView: View {
    let charm: Charm
    @ObservedObject var state: PhotoRitualState
    @ObservedObject private var store = PhotoCharmStore.shared
    var previewImage: NSImage? = nil
    var previewNote: String? = nil
    var previewDesign: LocketDesign? = nil
    var generic = false
    var fixedAngle: Double? = nil
    var displayScale: CGFloat = 1
    private static let lids = Dictionary(uniqueKeysWithValues: LocketDesign.allCases.compactMap { design in load(design.lidResource).map { (design, $0) } })
    private static let shells = Dictionary(uniqueKeysWithValues: LocketDesign.allCases.compactMap { design in load(design.shellResource).map { (design, $0) } })
    static func lid(for design: LocketDesign) -> NSImage? { lids[design] }
    private var design: LocketDesign { previewDesign ?? (generic ? .heart : store.locketDesign) }
    static let sample = load("photo-sample")
    static let clip = load("photo-clip")
    private static func load(_ name: String) -> NSImage? {
        AppResources.bundle.url(forResource: name, withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }
    var body: some View {
        TimelineView(.animation(paused: !state.animating)) { timeline in
            Canvas { ctx, _ in
                ctx.scaleBy(x: displayScale, y: displayScale)
                draw(&ctx, at: timeline.date)
            }
        }
        .frame(width: 224 * displayScale, height: 120 * displayScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(charm.plaqueName)
        .accessibilityValue(charm == .locket ? ((fixedAngle ?? (state.opened ? 145 : 0)) > 90 ? "Open" : "Closed") : (previewNote ?? store.record(charm)?.note ?? ""))
        .accessibilityAction(named: Text(charm == .locket ? (state.opened ? "Close the locket" : "Open the locket") : "Hang the next photo")) { state.perform(charm) }
    }
    private func draw(_ ctx: inout GraphicsContext, at date: Date) {
        let pose = state.printPose(at: date)
        let photo = generic ? nil : (previewNote != nil ? previewImage : store.image(charm, index: pose.index))
        let note = generic ? "" : (previewNote ?? store.record(charm, index: pose.index)?.note ?? "")
        if charm == .photoPrint {
            var paper = ctx
            paper.opacity = pose.opacity
            paper.translateBy(x: 112 + pose.x, y: 64 + pose.y)
            paper.rotate(by: .radians(pose.angle)); paper.scaleBy(x: pose.scale, y: pose.scale)
            paper.translateBy(x: -112, y: -64)
            let rect = CGRect(x: 72, y: 21, width: 80, height: 98)
            paper.fill(Path(roundedRect: rect.offsetBy(dx: 0.5, dy: 1), cornerRadius: 0.8), with: .color(Color(red: 0.68, green: 0.63, blue: 0.52)))
            paper.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.985, blue: 0.94), Color(red: 0.93, green: 0.90, blue: 0.83)]), startPoint: CGPoint(x: 72, y: 21), endPoint: CGPoint(x: 152, y: 119)))
            paper.stroke(Path { p in p.move(to: CGPoint(x: 73, y: 21.5)); p.addLine(to: CGPoint(x: 151, y: 21.5)) }, with: .color(.white.opacity(0.8)), lineWidth: 0.7)
            // Contact shadow from the front jaw, fixed to the paper beneath it.
            paper.fill(Path(roundedRect: CGRect(x: 103, y: 26.5, width: 18, height: 2), cornerRadius: 1), with: .color(.black.opacity(0.14)))
            let aperture = CGRect(x: 78, y: 29, width: 68, height: 68)
            drawPhoto(&paper, photo, rect: aperture, heart: false)
            if !note.isEmpty {
                paper.draw(Text(note).font(Font(PhotoFonts.font(10))).foregroundColor(Color(red: 0.19, green: 0.18, blue: 0.16)), at: CGPoint(x: 112, y: 107))
            }
            if let clip = Self.clip {
                var jaw = ctx
                jaw.translateBy(x: 112, y: 8); jaw.scaleBy(x: 1, y: 1 - pose.lift * 0.10); jaw.translateBy(x: -112, y: -8)
                jaw.draw(Image(nsImage: clip), in: CGRect(x: 97, y: 1, width: 30, height: 30))
            }
            ctx.stroke(Path { p in p.move(to: CGPoint(x: 112, y: 9)); p.addCurve(to: CGPoint(x: 114, y: 7), control1: CGPoint(x: 108, y: 12), control2: CGPoint(x: 108, y: 5)) }, with: .color(Color(red: 0.49, green: 0.38, blue: 0.23)), lineWidth: 0.9)
        } else {
            let angle = fixedAngle ?? state.angle(at: date)
            let body = design.bodyRect, aperture = design.aperture
            if let metal = Self.shells[design] { ctx.draw(Image(nsImage: metal), in: CGRect(x: 64, y: 0, width: 96, height: 96)) }
            drawPhoto(&ctx, photo, rect: aperture, heart: true)
            let rim = design.path(in: aperture)
            ctx.stroke(rim, with: .color(Color(red: 0.32, green: 0.20, blue: 0.07)), lineWidth: 1.7)
            ctx.stroke(design.path(in: aperture.insetBy(dx: -1.3, dy: -1.3)), with: .color(Color(red: 0.92, green: 0.73, blue: 0.35)), lineWidth: 1)
            var lid = ctx
            let c = cos(angle * .pi / 180), pivot = design.pivot
            lid.concatenate(CGAffineTransform(a: c, b: 0, c: 0, d: 1, tx: pivot * (1 - c), ty: 0))
            lid.clip(to: design.path(in: body.insetBy(dx: -0.5, dy: -0.5)))
            if let metal = angle > 90 ? Self.shells[design] : Self.lids[design] { lid.draw(Image(nsImage: metal), in: CGRect(x: 64, y: 0, width: 96, height: 96)) }
            if angle > 90 {
                lid.fill(design.path(in: body), with: .color(Color(red: 0.37, green: 0.23, blue: 0.08).opacity(0.30)))
                lid.stroke(design.path(in: body.insetBy(dx: 4, dy: 4)), with: .color(Color(red: 0.97, green: 0.81, blue: 0.45)), lineWidth: 0.8)
            }
            ctx.fill(Path(roundedRect: CGRect(x: pivot - 1.8, y: design.hingeY, width: 2.4, height: 12), cornerRadius: 0.7), with: .linearGradient(Gradient(colors: [Color(red: 0.57, green: 0.36, blue: 0.12), Color(red: 0.98, green: 0.83, blue: 0.49), Color(red: 0.68, green: 0.45, blue: 0.17)]), startPoint: CGPoint(x: pivot - 1.8, y: 0), endPoint: CGPoint(x: pivot + 0.6, y: 0)))
            for y in [design.hingeY + 4, design.hingeY + 8] {
                ctx.stroke(Path { p in p.move(to: CGPoint(x: pivot - 1.65, y: y)); p.addLine(to: CGPoint(x: pivot + 0.45, y: y)) }, with: .color(Color(red: 0.39, green: 0.24, blue: 0.08).opacity(0.7)), lineWidth: 0.45)
            }
        }
    }
    private func drawPhoto(_ ctx: inout GraphicsContext, _ photo: NSImage?, rect: CGRect, heart: Bool) {
        var local = ctx
        local.clip(to: heart ? design.path(in: rect) : Path(rect))
        if let photo = photo ?? Self.sample {
            let side = max(rect.width, rect.height)
            local.draw(Image(nsImage: photo), in: CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
        }
        // Printed emulsion is flush with the paper; only the locket is recessed.
        if !heart {
            local.fill(Path(rect), with: .linearGradient(Gradient(colors: [.white.opacity(0.04), .clear]), startPoint: rect.origin, endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
            return
        }
        let mask = design.path(in: rect)
        var edge = local
        edge.translateBy(x: 0.3, y: 0.6)
        edge.stroke(mask, with: .color(.black.opacity(0.20)), lineWidth: 1.5)
        local.fill(Path(rect), with: .linearGradient(Gradient(stops: [
            .init(color: .white.opacity(0.16), location: 0),
            .init(color: .white.opacity(0.035), location: 0.40),
            .init(color: .clear, location: 0.43),
            .init(color: .clear, location: 0.85),
            .init(color: .black.opacity(0.035), location: 1)
        ]), startPoint: rect.origin, endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
        local.stroke(mask, with: .color(.white.opacity(0.24)), lineWidth: 0.45)
    }
}

extension RopeModel {
    func photoHit(_ point: CGPoint) -> Bool {
        let dx = point.x - endPoint.x, dy = point.y - endPoint.y, a = endAngle
        return PhotoGeometry.hit(CGPoint(x: 112 + dx * cos(a) + dy * sin(a),
                                         y: 9 - dx * sin(a) + dy * cos(a)), charm: charm, state: photoRitual, design: PhotoCharmStore.shared.locketDesign)
    }
}
