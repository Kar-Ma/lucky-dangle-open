import Foundation
import AppKit

struct RopePoint {
    var x: Double, y: Double
    var px: Double, py: Double  // previous position; (x - px) is the implicit velocity

    init(_ x: Double, _ y: Double) {
        self.x = x; self.y = y; self.px = x; self.py = y
    }
}

/// Verlet rope, ported from the portfolio's ThemeCord: N points integrated with
/// position-verlet, distance constraints between neighbors, anchored at the top.
/// Coordinates are view-local: origin at the panel's top-left, y grows downward.
final class RopeModel: ObservableObject {
    // Redraw driver: bump once per physics step, views observe this.
    @Published private(set) var tick = 0

    @Published var charm: Charm = .nazar { didSet { if oldValue != charm { if oldValue == .snowGlobe { snowfall.reset() }; photoRitual.close() } } }
    var kissStarted = -Double.infinity
    let snowfall = Snowfall()
    let photoRitual = PhotoRitualState()

    static let count = 12
    static let segment = 15.5

    /// Per-instance rope geometry: the gallery miniatures hang on shorter
    /// threads (segmentScale < 1) so the charm, not the rope, dominates.
    /// Mutable since Aug 11: the cord-length setting retunes a live rope
    /// via setSegmentScale.
    private(set) var segmentLength: Double
    private(set) var restLength: Double
    /// A grab can stretch the rope to 1.4x before the cursor outruns the charm.
    private(set) var maxLength: Double
    /// Undangled height: far enough up that rope and charm sit entirely off-screen.
    private(set) var retractedY: Double

    private(set) var points: [RopePoint]
    private(set) var anchorX: Double

    /// Hanging height: just above the screen edge, so the thread emerges from the bezel.
    static let hangY = -4.0

    /// The anchor's actual target while dangled: lifted by the charm's hang
    /// offset, so a charm hanging below the rope end sits at the same screen
    /// height as one centered on it. Charm swaps glide there via the same
    /// easing as the drop.
    private var hangTarget: Double { Self.hangY - charm.hangOffset }

    /// The anchor eases between hangY and retractedY inside step(); the rope
    /// trailing behind is what makes the drop catch with a bounce.
    private(set) var anchorY: Double
    private(set) var isDangled = false
    /// True once undangled and fully settled — the simulation stops entirely.
    private var parked = false

    /// When set, the anchor glides toward this x inside step() (used by the
    /// Settings position control; nil once arrived or once a drag takes over).
    private var anchorXTarget: Double?

    /// Undangling starts with a short dip — the thread slips down off its hook
    /// before being pulled away (animation anticipation). Seconds left in the
    /// dip, and the dip's anchor target.
    private var dipRemaining = 0.0
    private var dipY = 0.0

    /// After the dip, the anchor lifts to retractedY over this many seconds
    /// (smoothstep-eased; the rope trailing behind adds the character).
    static let liftDuration = 0.3
    private var liftT = -1.0  // negative = not lifting
    private var liftFromY = 0.0

    var isDragging = false
    private var dragTarget: CGPoint?

    /// Supplies the cursor in view coordinates (nil when it can't be mapped);
    /// used for the rope brush-sway and the charm fidget-brush.
    var mouseProvider: () -> CGPoint? = { nil }

    /// Cursor velocity, EMA-smoothed across substeps so one frame's mouse
    /// delta reads as a short stroke instead of a single-substep kick.
    private var lastMouse: CGPoint?
    private var mouseVX = 0.0
    private var mouseVY = 0.0
    /// Fired when the user re-hangs the charm somewhere new (for persistence).
    var onAnchorChanged: (Double) -> Void = { _ in }

    /// Entrance character knobs. The launch/summon drop arrives with a
    /// sideways kick and a quick exponential ease; the About curator's big
    /// zoomed miniature magnifies both into violence, so it dials them down
    /// (kick scaled, ease softened) for a calmer, uncropped arrival.
    var entranceKickScale = 1.0
    var dropEase = 0.08

    /// Cursor y above this = the charm is "lifted off its hook" and the anchor
    /// slides horizontally to follow the hand. Miniatures turn this off:
    /// a gallery charm has nowhere to be re-hung.
    var allowsUnhook = true
    private let unhookY = 60.0
    private var minAnchorX = 90.0
    private var maxAnchorX = 1000.0

    private var elapsed: Double = 0
    private var lastFrameTime: CFTimeInterval = 0
    private var accumulator: Double = 0

    /// Redraw thrift (Aug 15, battery reports): the idle wind means a dangled
    /// rope never stops moving, so every frame published = a SwiftUI redraw at
    /// display rate, forever (~30% of a core measured, at rest). The sim keeps
    /// its fixed 120Hz steps — the FEEL is untouched — but once per-frame
    /// motion has stayed sub-pixel for a second, tick publishes at 1/5 rate:
    /// the slow wind lean reads identically, the redraws drop fivefold. Any
    /// real motion (drag, flick, brush, drop, glide) restores full rate on
    /// the next frame.
    private var frameCounter = 0
    private var idleStreak = 0

    var endPoint: CGPoint {
        CGPoint(x: points[Self.count - 1].x, y: points[Self.count - 1].y)
    }

    func point(at i: Int) -> CGPoint {
        CGPoint(x: points[i].x, y: points[i].y)
    }

    /// Local thread direction at point i, as a clockwise rotation from vertical.
    func angle(at i: Int) -> Double {
        let a = points[max(i - 1, 0)], b = points[i]
        return atan2(b.x - a.x, b.y - a.y)
    }

    /// Position and thread direction at fraction t (0 = anchor, 1 = free end),
    /// interpolated between rope points, for placing elements off the physics grid.
    func interpolated(at t: Double) -> (point: CGPoint, angle: Double) {
        let s = min(max(t, 0), 1) * Double(Self.count - 1)
        let i = min(Int(s), Self.count - 2)
        let f = s - Double(i)
        let a = points[i], b = points[i + 1]
        return (
            CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f),
            atan2(b.x - a.x, b.y - a.y)
        )
    }

    /// Direction of the last segment, as a clockwise rotation from vertical.
    var endAngle: Double {
        let a = points[Self.count - 2], b = points[Self.count - 1]
        return atan2(b.x - a.x, b.y - a.y)
    }

    init(anchorX: Double, viewWidth: Double, segmentScale: Double = 1) {
        let seg = Self.segment * segmentScale
        let rest = Double(Self.count - 1) * seg
        let retracted = -(rest + 90)
        self.anchorX = anchorX
        self.maxAnchorX = viewWidth - 90
        segmentLength = seg
        restLength = rest
        maxLength = rest * 1.4
        retractedY = retracted
        anchorY = retracted
        // Born retracted; the first setDangled(true) is the launch entrance.
        points = (0..<Self.count).map { i in
            RopePoint(anchorX, retracted + Double(i) * seg)
        }
    }

    /// Retune the rope's length on a LIVE rope (the cord-length setting).
    /// While dangled the constraint solver walks the points to the new rest
    /// length over a few frames — the cord visibly grows or shrinks in the
    /// hand, no snap. Parked ropes reposition wholesale so nothing peeks
    /// on-screen at the new length.
    func setSegmentScale(_ scale: Double) {
        let seg = Self.segment * scale
        segmentLength = seg
        restLength = Double(Self.count - 1) * seg
        maxLength = restLength * 1.4
        retractedY = -(restLength + 90)
        if !isDangled {
            anchorY = retractedY
            for i in 0..<Self.count {
                points[i] = RopePoint(anchorX, retractedY + Double(i) * seg)
            }
        } else {
            parked = false
            lastFrameTime = 0
        }
    }

    /// Resize the model's world (the charm-size setting zooms the drawing,
    /// so the model's width in pre-zoom units changes with it). The anchor
    /// keeps its screen FRACTION; the whole rope shifts rigidly with it —
    /// a shift, not a yank, so the retune never swings the charm.
    func setWorld(viewWidth: Double, keepFraction f: Double) {
        maxAnchorX = viewWidth - 90
        let newX = min(max(f * viewWidth, minAnchorX), maxAnchorX)
        let dx = newX - anchorX
        anchorX = newX
        guard dx != 0 else { return }
        for i in 0..<Self.count {
            points[i].x += dx
            points[i].px += dx
        }
    }

    /// Summon or banish the charm. The anchor's height animates toward its new
    /// target inside step() and the rope physics does the rest.
    func setDangled(_ dangled: Bool) {
        if !dangled { if charm == .snowGlobe { snowfall.reset() }; photoRitual.close() }
        isDangled = dangled
        parked = false
        lastFrameTime = 0
        if dangled {
            // Sideways kick so the charm arrives with a swing instead of a
            // plumb drop (the same character the old launch nudge gave).
            points[Self.count - 1].px += Double.random(in: 18...26)
                * (Bool.random() ? 1 : -1) * entranceKickScale
        } else {
            dipRemaining = 0.18
            dipY = anchorY + 16
        }
    }

    /// Called once per screen refresh by the display link. The simulation
    /// itself always advances in fixed 1/120s steps (variable dt destabilizes
    /// verlet constants); the accumulator carries the remainder between frames.
    func displayTick() {
        if parked { return }
        let now = CACurrentMediaTime()
        let dt = lastFrameTime == 0 ? 1.0 / 120.0 : min(now - lastFrameTime, 0.1)
        lastFrameTime = now
        accumulator += dt
        guard accumulator >= 1.0 / 120.0 else { return }
        // How far things visibly move THIS display frame decides the redraw
        // cadence — endpoint (swing + charm rotation), a mid point (brush
        // sway bends the rope without moving the end), and the anchor (glide).
        let e0 = points[Self.count - 1], m0 = points[Self.count / 2], a0 = anchorX
        while accumulator >= 1.0 / 120.0 {
            step()
            accumulator -= 1.0 / 120.0
        }
        if charm == .snowGlobe { snowfall.update(now: now, point: endPoint, angle: endAngle) }
        frameCounter &+= 1
        let e1 = points[Self.count - 1], m1 = points[Self.count / 2]
        let moved = abs(e1.x - e0.x) + abs(e1.y - e0.y)
            + abs(m1.x - m0.x) + abs(m1.y - m0.y) + abs(anchorX - a0)
        if isDragging || anchorXTarget != nil || moved > 0.3 || (charm == .snowGlobe && snowfall.moving) {
            idleStreak = 0
        } else {
            idleStreak += 1
        }
        // Full rate while anything real moves and for a settle-second after;
        // then every 5th frame carries the wind lean. (publish once per
        // frame, not once per substep, as ever.)
        if idleStreak < 120 || frameCounter % 5 == 0 { tick &+= 1 }
    }

    // Portfolio constants are tuned for 60fps; this runs at 120Hz, so gravity
    // scales by dt² (0.5 → 0.125) and damping by sqrt (0.96 → 0.98).
    private func step() {
        elapsed += 1.0 / 120.0

        // Horizontal glide toward a position picked in Settings: constant
        // carry speed with a soft ease-out arrival. Proportional easing reads
        // as a yank (initial speed grows with distance); a charm is carried
        // gently, not yanked.
        if let target = anchorXTarget {
            let dx = target - anchorX
            anchorX += max(-3.6, min(3.6, dx * 0.02))
            if abs(target - anchorX) < 0.5 {
                anchorX = target
                anchorXTarget = nil
            }
        }

        // Anchor motion. Dropping: exponential ease toward the hang point —
        // fast release, gentle arrival, the rope's inertia supplies the bounce.
        // Undangling: dip first (anticipation), then a fixed-duration eased
        // lift so "how long is the pull-up" is a single number in seconds.
        if isDangled {
            liftT = -1
            anchorY += (hangTarget - anchorY) * dropEase
            if abs(anchorY - hangTarget) < 0.5 { anchorY = hangTarget }
        } else if dipRemaining > 0 {
            dipRemaining -= 1.0 / 120.0
            anchorY += (dipY - anchorY) * 0.15
            if dipRemaining <= 0 {
                liftT = 0
                liftFromY = anchorY
            }
        } else if liftT >= 0 {
            liftT += 1.0 / 120.0
            let p = min(liftT / Self.liftDuration, 1)
            let eased = p * p * (3 - 2 * p)  // smoothstep
            anchorY = liftFromY + (retractedY - liftFromY) * eased
            if p >= 1 { liftT = -1 }
        }

        let damping = 0.98
        let gravity = 0.125
        // Idle wind: one slow, coherent lean for the whole rope (two beat
        // frequencies so it never loops obviously), strongest at the free end.
        // Per-point phase offsets fight the constraint solver and read as jitter.
        let wind = 0.0035 * sin(elapsed * 0.55) + 0.002 * sin(elapsed * 1.3 + 0.8)

        for i in 1..<Self.count {
            var p = points[i]
            let vx = (p.x - p.px) * damping
            let vy = (p.y - p.py) * damping
            p.px = p.x; p.py = p.y
            p.x += vx + wind * (Double(i) / Double(Self.count - 1))
            p.y += vy + gravity
            points[i] = p
        }

        let mouse = mouseProvider()
        if let m = mouse, !isDragging {
            if let last = lastMouse {
                mouseVX = mouseVX * 0.75 + (m.x - last.x) * 0.25
                mouseVY = mouseVY * 0.75 + (m.y - last.y) * 0.25
            }
            lastMouse = m

            // Fidget-brush: the cursor is a soft fingertip against the charm
            // body (hanging hangOffset below the rope end). Touch eases the
            // charm AWAY from the cursor — never toward it; sticking to the
            // hand is what a real grab (drag) is for. Squared falloff keeps an
            // edge graze a whisper and lets a resting cursor settle the charm
            // leaning just clear of it, with no boundary jitter. A second term
            // carries the charm along the cursor's own motion, so a slow pass
            // barely stirs it and a swipe sends it swinging — capped so it
            // swats, never launches. Vertical response is muted: a hanging
            // thing swings aside, it doesn't heave.
            let end = points[Self.count - 1]
            let ea = endAngle
            let off = charm.hangOffset
            let cx = end.x + off * sin(ea), cy = end.y + off * cos(ea)
            let dxm = cx - m.x, dym = cy - m.y
            let dm = (dxm * dxm + dym * dym).squareRoot()
            let reach = 40.0
            if dm < reach, dm > 0.5 {
                let pen = (reach - dm) / reach
                let push = pen * pen * 0.4
                let carry = pen * 0.1
                let sx = (dxm / dm) * push + max(-14, min(14, mouseVX)) * carry
                let sy = (dym / dm) * push + max(-14, min(14, mouseVY)) * carry
                points[Self.count - 1].x += sx
                points[Self.count - 1].y += sy * 0.35
            }
            // Brush-sway: rope points dodge a passing cursor (never the charm's own).
            for i in 1..<(Self.count - 2) {
                var p = points[i]
                let dx = p.x - m.x, dy = p.y - m.y
                let d2 = dx * dx + dy * dy
                if d2 < 1600, d2 > 1 {
                    let d = d2.squareRoot()
                    let f = ((40 - d) / 40) * 0.8
                    p.x += (dx / d) * f
                    p.y += (dy / d) * f
                    points[i] = p
                }
            }
        } else {
            // Cursor gone (other screen) or grabbed: forget the velocity so a
            // returning cursor doesn't arrive with a phantom swipe.
            lastMouse = nil
            mouseVX = 0
            mouseVY = 0
        }

        // Unhook-and-slide: while the charm is held near the top edge, the
        // anchor follows it horizontally.
        if isDragging, allowsUnhook, let t = dragTarget, t.y < unhookY {
            anchorX += (t.x - anchorX) * 0.12
            anchorX = min(max(anchorX, minAnchorX), maxAnchorX)
        }

        for _ in 0..<5 {
            points[0].x = anchorX
            points[0].y = anchorY
            if isDragging, let t = dragTarget {
                points[Self.count - 1].x = t.x
                points[Self.count - 1].y = t.y
            }
            for i in 0..<(Self.count - 1) {
                var a = points[i], b = points[i + 1]
                let dx = b.x - a.x, dy = b.y - a.y
                let d = max((dx * dx + dy * dy).squareRoot(), 0.0001)
                let diff = (d - segmentLength) / d / 2
                let ox = dx * diff, oy = dy * diff
                if i == 0 {
                    // anchor is immovable, the neighbor takes the full correction
                    b.x -= ox * 2; b.y -= oy * 2
                } else if isDragging, i == Self.count - 2 {
                    // pinned charm is immovable while dragged
                    a.x += ox * 2; a.y += oy * 2
                } else {
                    a.x += ox; a.y += oy
                    b.x -= ox; b.y -= oy
                }
                points[i] = a; points[i + 1] = b
            }
        }

        // Fully retracted and still → stop simulating until the next summon,
        // so an undangled charm costs nothing.
        if !isDangled, anchorY == retractedY {
            let e = points[Self.count - 1]
            if abs(e.x - e.px) + abs(e.y - e.py) < 0.05 {
                parked = true
                lastFrameTime = 0
            }
        }
    }

    /// Debug aid: advance the simulation by fixed steps without wall-clock time,
    /// so dangle/undangle physics can be checked headlessly (see main.swift).
    func advance(seconds: Double) {
        for _ in 0..<Int(seconds * 120) where !parked { step() }
    }

    // MARK: - Dragging

    func dragMoved(to p: CGPoint) {
        isDragging = true
        anchorXTarget = nil  // a hand on the charm outranks the glide
        // The hand holds the charm BODY, but the physics pin is the rope end
        // at the charm's top attach point — place it hangOffset short of the
        // cursor along the taut-rope line, so the grip feels centered on the
        // body instead of pinching its top hem.
        let dx = p.x - anchorX, dy = p.y - anchorY
        let d = max((dx * dx + dy * dy).squareRoot(), 1)
        // Clamp the grab to max stretch so it feels like a cord, not a rubber band.
        let c = min(max(d - charm.hangOffset, 1), maxLength)
        dragTarget = CGPoint(x: anchorX + dx / d * c, y: anchorY + dy / d * c)
    }

    func dragEnded() {
        isDragging = false
        dragTarget = nil
        onAnchorChanged(anchorX)
    }

    func flick() {
        points[Self.count - 1].px += Double.random(in: 18...26) * (Bool.random() ? 1 : -1)
    }

    /// Re-hang at a horizontal fraction of the screen (0 = left, 1 = right),
    /// clamped to the same margins as manual sliding. The anchor glides there
    /// inside step() — snapping it instantly yanks the rope violently.
    func hang(atFraction f: Double, viewWidth: Double) {
        let x = min(max(viewWidth * f, minAnchorX), maxAnchorX)
        anchorXTarget = x
        parked = false
        lastFrameTime = 0
        onAnchorChanged(x)
    }

}
