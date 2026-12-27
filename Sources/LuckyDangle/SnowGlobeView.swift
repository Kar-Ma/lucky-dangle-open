import SwiftUI
import JavaScriptCore

/// A rope owns its water, including flakes currently at rest. The scene
/// artwork can change without replacing suspended grains.
final class Snowfall {
    private static let context: JSContext? = {
        guard let url = AppResources.bundle.url(forResource: "globe-water", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8),
              let context = JSContext() else { return nil }
        context.evaluateScript(source)
        return context
    }()
    private lazy var water = Self.context?.objectForKeyedSubscript("GlobeWater")?.construct(withArguments: [])
    private lazy var buffer = water?.forProperty("points")
    private var lastTime: Double?
    private(set) var points: [Float] = []
    private(set) var ritualStart = -Double.infinity
    private(set) var moving = false

    func update(now: Double, point: CGPoint, angle: Double) {
        let dt = now - (lastTime ?? now - 1 / 60.0)
        lastTime = now
        moving = water?.invokeMethod("update", withArguments: [dt, point.x, point.y, angle])?.toBool() ?? false
        guard moving || points.isEmpty, let buffer, let ctx = Self.context?.jsGlobalContextRef,
              let obj = JSValueToObject(ctx, buffer.jsValueRef, nil) else { return }
        let count = JSObjectGetTypedArrayLength(ctx, obj, nil)
        guard let bytes = JSObjectGetTypedArrayBytesPtr(ctx, obj, nil) else { return }
        points = Array(UnsafeBufferPointer(start: bytes.assumingMemoryBound(to: Float.self), count: count))
    }

    func blizzard() {
        ritualStart = ProcessInfo.processInfo.systemUptime
        water?.invokeMethod("ritual", withArguments: [])
    }

    func reset() {
        lastTime = nil
        ritualStart = -.infinity
        water = Self.context?.objectForKeyedSubscript("GlobeWater")?.construct(withArguments: [])
        buffer = water?.forProperty("points")
        points.removeAll()
        moving = false
    }
}

enum GlobeScene: String, CaseIterable {
    case cabin = "Cabin", pine = "Bottlebrush pine", town = "Canal town"
    var asset: String {
        switch self {
        case .cabin: return "snow-globe"
        case .pine: return "snow-pine"
        case .town: return "snow-town"
        }
    }
}

struct SnowGlobeView: View {
    @AppStorage("snowGlobeScene") private var scene = GlobeScene.cabin
    static let size = CGSize(width: 64, height: 83)
    var snowfall: Snowfall?
    var tick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static func image(_ name: String) -> NSImage? {
        AppResources.bundle.url(forResource: name, withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }
    private static let globes = Dictionary(uniqueKeysWithValues: GlobeScene.allCases.map { ($0, image($0.asset)) })
    var body: some View {
        ZStack(alignment: .topLeading) {
            if let globe = Self.globes[scene] ?? nil { Image(nsImage: globe).resizable() }
            if let snowfall {
                let age = ProcessInfo.processInfo.systemUptime - snowfall.ritualStart
                if !reduceMotion {
                    Canvas { context, _ in
                        var grains = Path()
                        let points = snowfall.points
                        for i in stride(from: 0, to: points.count, by: 3) {
                            let x = CGFloat(points[i]), y = CGFloat(points[i + 1]), r = CGFloat(points[i + 2])
                            grains.addEllipse(in: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
                        }
                        context.fill(grains, with: .color(.white.opacity(0.93)))
                    }
                }
                if (reduceMotion && age >= 0 && age < 0.6) || (!reduceMotion && age > 3.5 && age < 5.9) {
                    let u = reduceMotion ? 0.5 : (age - 3.5) / 2.4
                    Text("✦").font(.system(size: 7)).foregroundStyle(.yellow)
                        .position(x: 32 + 7*sin(u*5), y: 28 + 37*u)
                }
            }
        }.frame(width: 64, height: 83)
    }
}
