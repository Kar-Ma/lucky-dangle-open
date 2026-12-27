import AppKit
import KeyboardShortcuts
#if !LUCKYDANGLE_MAS
import Sparkle
#endif
import SwiftUI

// Window-server hooks for cursor control from a background app. macOS
// silently drops NSCursor.set() from inactive apps — and this accessory
// app is nearly always inactive. The instrumented run proved our cursor
// code fires correctly (688 openHand calls in one hover); the system just
// refused to render them. This connection property is the established
// overlay-app fix (private API; fine for direct distribution — the `mas`
// build channel compiles it out, see STORES.md).
#if LUCKYDANGLE_MAS
/// The Mac App Store build carries no private window-server hook (App
/// Review scans binaries for these symbols). The hover hand cursor is the
/// one thing lost there — decided Aug 31.
func enableBackgroundCursorControl() {}
#else
private typealias CGSConnectionID = UInt32
@_silgen_name("CGSMainConnectionID")
private func CGSMainConnectionID() -> CGSConnectionID
@_silgen_name("CGSSetConnectionProperty")
private func CGSSetConnectionProperty(
    _ cid: CGSConnectionID, _ ownerCid: CGSConnectionID,
    _ key: CFString, _ value: CFTypeRef
) -> CGError

func enableBackgroundCursorControl() {
    let cid = CGSMainConnectionID()
    _ = CGSSetConnectionProperty(cid, cid, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
}
#endif

/// Hosting view that opens the charm's context menu on right-click. The panel
/// only receives mouse events while the cursor is over the charm (see the
/// hit-test timer), so any right-click that lands here is a click on the charm.
final class CharmHostingView: NSHostingView<CharmView> {
    var menuProvider: (() -> NSMenu)?
    private var frameLink: CADisplayLink?

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = menuProvider?() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    // Drive the physics from the display link so simulation steps land in
    // lockstep with screen refreshes; a plain Timer drifts against the
    // display and reads as stutter.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, frameLink == nil else { return }
        let link = displayLink(target: self, selector: #selector(frameTick(_:)))
        link.add(to: .main, forMode: .common)
        frameLink = link
        // .activeAlways: cursor feedback must work even though the app never
        // becomes active (nonactivating panel, accessory app)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.cursorUpdate, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil
        ))
    }

    // MARK: - Cursor: open hand over the charm, arrow elsewhere

    private func updateCursor(with event: NSEvent) {
        guard !rootView.model.isDragging else { return }  // the gesture holds closedHand
        var p = convert(event.locationInWindow, from: nil)
        // Normalize to y-down (model space). When this view isn't flipped the
        // conversion comes back y-up — which went unnoticed while the charm
        // hung near the panel's vertical middle, where the mirror error was
        // smaller than the hit box, and broke when charms moved lower.
        if !isFlipped { p.y = bounds.height - p.y }
        // miniatures render zoomed; events arrive in view points, hit math
        // runs in model points
        p.x /= rootView.zoom
        p.y /= rootView.zoom
        // charms hang below the rope end now; center the hot zone on the body
        let end = rootView.model.endPoint
        let a = rootView.model.endAngle
        let off = CharmView.hangOffset(for: rootView.model.charm)
        let cx = end.x + off * sin(a), cy = end.y + off * cos(a)
        let r = CharmView.charmSize / 2 + 12
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_CURSOR_DEBUG"] != nil {
            NSLog("LDCUR updateCursor p=(%.0f,%.0f) c=(%.0f,%.0f) flipped=%d hit=%d",
                  p.x, p.y, cx, cy, isFlipped ? 1 : 0,
                  (abs(p.x - cx) < r && abs(p.y - cy) < r) ? 1 : 0)
        }
        if rootView.model.charm.isPhotoCharm ? rootView.model.photoHit(p) : (abs(p.x - cx) < r && abs(p.y - cy) < r) {
            NSCursor.openHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(with: event)
    }

    override func mouseMoved(with event: NSEvent) {
        updateCursor(with: event)
    }

    @objc private func frameTick(_ link: CADisplayLink) {
        // don't simulate into a hidden window (e.g. the closed settings
        // window keeps its views alive)
        guard let w = window, w.isVisible else { return }
        rootView.model.displayTick()
    }

    required init(rootView: CharmView) {
        super.init(rootView: rootView)
    }

    @objc required dynamic init?(coder: NSCoder) {
        fatalError("not used")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: NSPanel!
    private var hosting: CharmHostingView!
    private var model: RopeModel!
    private var hitTestTimer: Timer?
    private var settingsWindow: NSWindow?
    /// Sparkle auto-updates. Like the other rituals, the updater sleeps in
    /// the bare debug binary (Sparkle needs a real bundle + SUFeedURL) and
    /// wakes in the packaged app.
#if !LUCKYDANGLE_MAS
    private var updaterController: SPUStandardUpdaterController?
#endif

    /// Tall enough for the longest cord at the biggest size (cord 1.6 ×
    /// zoom 1.6 ≈ 437px of rope + the charm below it). The panel is
    /// transparent and click-through outside the charm, so height is free.
    private let panelHeight: CGFloat = 640
    private let anchorDefaultsKey = "anchorFraction"
    private let charmDefaultsKey = "charm"
    private let dangledDefaultsKey = "dangled"
    private let sentToBackDefaultsKey = "sentToBack"
    private let cordScaleDefaultsKey = "cordScale"
    private let charmZoomDefaultsKey = "charmZoom"

    /// The two tailoring knobs (Settings → General): cord length scales the
    /// rope model's segments; charm size zooms the whole drawing. Physics
    /// always runs in model units — the FEEL never changes, only the cloth.
    private var cordScale: Double = 1
    private var charmZoom: Double = 1
    /// The model's world width in pre-zoom units; the drawing multiplies by
    /// charmZoom to fill the panel exactly.
    private var worldWidth: Double { panel.frame.width / charmZoom }

    /// Sent to back, the charm hangs behind every window, over the desktop —
    /// out of the way without being undangled and forgotten (Karthik's own
    /// usage pattern, Aug 11). Backstop-menu level sits below normal windows
    /// but above the desktop icons.
    /// The frame of the display the panel spans, kept for the 30Hz hit
    /// test — the cursor only counts while it is on the charm's own screen.
    private var hangScreenFrame: NSRect = .zero

    private var sentToBack = false
    private static let backLevel =
        NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.backstopMenu)))

    func applicationDidFinishLaunching(_ notification: Notification) {
#if !LUCKYDANGLE_MAS
        // Neither ritual belongs in the App Store build: the sandbox cannot
        // read the bare binary's old suite, and the App Store does the
        // updating.
        migrateBareBinaryDefaultsIfNeeded()
        if Bundle.main.bundleIdentifier != nil {
            updaterController = SPUStandardUpdaterController(
                startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        }
#endif
        enableBackgroundCursorControl()
        setUpPanel()
        setUpStatusItem()
        startHitTesting()
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_OPEN_GALLERY"] == "1" {
            showSettings(tab: .gallery)
        }
        model.photoRitual.onChange = { [weak self] in guard let self else { return }; self.statusItem.menu = self.buildMenu(context: false) }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.model.photoRitual.close() }
        }

        // Displays change: resolution switches, monitors come and go. The
        // panel re-spans the new main screen and the charm keeps its
        // fractional spot — before this, the panel stayed at the old
        // geometry until relaunch.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.repositionPanel()
            // the "Hang from" slot lists whatever is attached right now
            self.statusItem.menu = self.buildMenu(context: false)
        }

        // The model is born retracted, so summoning here doubles as the launch
        // entrance: the charm drops in from the top edge and catches.
        if UserDefaults.standard.object(forKey: dangledDefaultsKey) as? Bool ?? true {
            model.setDangled(true)
        }
        KeyboardShortcuts.onKeyDown(for: .toggleDangle) { [weak self] in
            self?.toggleDangle()
        }
        KeyboardShortcuts.onKeyDown(for: .flickCharm) { [weak self] in
            self?.performRitual()
        }
        KeyboardShortcuts.onKeyDown(for: .toggleDepth) { [weak self] in
            self?.toggleDepth()
        }
    }

    // MARK: - The charm's ritual (one action slot, answered per charm)

    /// Every charm has exactly one ritual — the same menu slot and the same
    /// shortcut, but each charm answers in its own way. Flick is the default.
    /// (Titles live on Charm, shared with the gallery cards.)
    private var ritualMenuTitle: String { model.charm == .locket && model.photoRitual.opened ? "Close the locket" : model.charm.ritualTitle }

    @objc private func performRitual() {
        switch model.charm {
        case .mistletoe:
            if model.isDangled { model.kissStarted = ProcessInfo.processInfo.systemUptime }
        case .snowGlobe:
            if model.isDangled { model.snowfall.blizzard() }
        case .photoPrint, .locket:
            guard model.isDangled else { return }
            model.photoRitual.perform(model.charm)
        case .daruma:
            advanceDarumaEyes()
        case .nimbuMirchi:
            hangFreshGarland()
        case .ghanta:
            guard model.isDangled else { return }
            GhantaView.beginRing()
        case .drishti:
            guard model.isDangled else { return }
            DrishtiBommaiView.beginRepaint()
        case .chineseKnot:
            guard model.isDangled else { return }
            ChineseKnotView.beginCinch()
        case .manekiNeko:
            guard model.isDangled else { return }
            ManekiNekoView.beginWave()
        case .scarab:
            guard model.isDangled else { return }
            ScarabView.beginFlare()
        case .himmeli:
            guard model.isDangled else { return }
            HimmeliView.beginTurn()
        default:
            guard model.isDangled else { return }
            model.flick()
        }
    }

    /// The gallery cards' ritual buttons land here for the parts of a ritual
    /// that live in GLOBAL state (defaults, static view animations, the menu
    /// bar icon); the card handles its own mini-rope physics (flicks, the
    /// garland re-drop). Unlike performRitual, this never touches the main
    /// hanging charm's rope and needs no isDangled guard.
    func performGalleryRitual(for charm: Charm) {
        switch charm {
        case .daruma:
            advanceDarumaEyes()
        case .nimbuMirchi:
            break  // the card owns the whole garland ritual: the refresh must
                   // wait for its miniature's pull-up (order sells the illusion)
        case .ghanta:
            GhantaView.beginRing()
        case .drishti:
            DrishtiBommaiView.beginRepaint()
        case .chineseKnot:
            ChineseKnotView.beginCinch()
        case .manekiNeko:
            ManekiNekoView.beginWave()
        case .scarab:
            ScarabView.beginFlare()
        case .himmeli:
            HimmeliView.beginTurn()
        default:
            break  // flick charms: the card's own mini rope takes the flick
        }
    }

    /// The nimbu-mirchi ritual: retire the old garland and hang a fresh one
    /// (the pull-up, then a new drop-in). The DRIED one is what leaves: the
    /// wilt clock resets only once it is off screen, so the drop-in is the
    /// fresh garland arriving — not the old one turning new mid-air.
    private func hangFreshGarland() {
        guard model.isDangled else {
            GarlandFreshness.refresh()  // hidden: no exit to stage, arrive fresh
            model.setDangled(true)
            return
        }
        model.setDangled(false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            // If the user re-hung it themselves mid-ritual, the old garland
            // is back and stays old — the ritual simply didn't complete.
            guard let self, !self.model.isDangled else { return }
            GarlandFreshness.refresh()
            self.model.setDangled(true)
        }
    }

    // MARK: - Bless a moment (luckydangle:// URL scheme)

    /// `open "luckydangle://bless"` is the whole blessing (Karthik's friend
    /// found the gap, Aug 11: with the charm already hanging, //dangle did
    /// nothing): bring it in front if it was sent back, summon it if it was
    /// hidden, then perform its ritual once the drop-in has landed. The
    /// plainer verbs stay for scripts that want exactly one thing: //dangle,
    /// //undangle, //flick. Registered via CFBundleURLTypes in the bundle's
    /// Info.plist, so this only fires for the packaged app.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "luckydangle" {
            switch url.host() {
            // //ritual is a silent alias: only bless is advertised, but the
            // obvious guess should also work (Karthik, Aug 12).
            case "bless", "ritual": bless()
            case "dangle" where !model.isDangled: toggleDangle()
            case "undangle" where model.isDangled: toggleDangle()
            case "flick" where model.isDangled: model.flick()
            // "Make it yours": the signed ownership stamp from the buyer's
            // welcome email or download page. Invalid tokens do nothing; a
            // good one is celebrated with the blessing ritual.
            case "yours":
                guard let token = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name == "license" })?.value else { break }
                if OwnershipStamp.adopt(token: token) != nil { bless() }
            default: break
            }
        }
    }

    private func bless() {
        if sentToBack { toggleDepth() }  // the moment deserves the front
        if model.isDangled {
            performRitual()
        } else if model.charm == .nimbuMirchi {
            // the garland ritual summons on its own — and arrives fresh;
            // a pre-dangle here would read as a comic double drop
            UserDefaults.standard.set(true, forKey: dangledDefaultsKey)
            performRitual()
            statusItem.menu = buildMenu(context: false)
        } else {
            toggleDangle()
            // let the drop-in land before the ritual, so the entrance and
            // the ritual read as two gestures, not a collision
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
                guard let self, self.model.isDangled else { return }
                self.performRitual()
            }
        }
    }

    // MARK: - Defaults migration

    /// The pre-bundle binary stored preferences under the bare process name;
    /// the bundle uses its bundle identifier. Carry the old values over once
    /// so charm, position, state, and shortcuts survive the transition.
    private func migrateBareBinaryDefaultsIfNeeded() {
        let defaults = UserDefaults.standard
        guard Bundle.main.bundleIdentifier != nil,
              !defaults.bool(forKey: "didMigrateBareDefaults"),
              let old = UserDefaults(suiteName: "LuckyDangle") else { return }
        defaults.set(true, forKey: "didMigrateBareDefaults")
        for key in [charmDefaultsKey, anchorDefaultsKey, dangledDefaultsKey,
                    "KeyboardShortcuts_toggleDangle", "KeyboardShortcuts_flickCharm"] {
            if defaults.object(forKey: key) == nil, let value = old.object(forKey: key) {
                defaults.set(value, forKey: key)
            }
        }
    }

    // MARK: - Overlay panel

    private func setUpPanel() {
        guard let screen = HangDisplay.resolve() else { return }
        hangScreenFrame = screen.frame

        // Full screen width so the charm can be re-hung anywhere along the top.
        let frame = NSRect(
            x: screen.frame.minX,
            y: screen.frame.maxY - panelHeight,
            width: screen.frame.width,
            height: panelHeight
        )

        // Default hang is right-of-center (matches SettingsView's .right stop):
        // out of the working view, where a charm on a real screen edge lives.
        let fraction = UserDefaults.standard.object(forKey: anchorDefaultsKey) as? Double ?? 0.88
        cordScale = UserDefaults.standard.object(forKey: cordScaleDefaultsKey) as? Double ?? 1
        charmZoom = UserDefaults.standard.object(forKey: charmZoomDefaultsKey) as? Double ?? 1
        // The model's world is the panel divided by the zoom, so drawn
        // positions land exactly on screen positions (the MiniDangle trick).
        let world = frame.width / charmZoom
        model = RopeModel(anchorX: world * fraction, viewWidth: world,
                          segmentScale: cordScale)
        if let raw = UserDefaults.standard.string(forKey: charmDefaultsKey),
           let saved = Charm(rawValue: raw) {
            model.charm = saved.isPhotoCharm && PhotoCharmStore.shared.record(saved) == nil ? .nazar : saved
        }
        model.onAnchorChanged = { [weak self] x in
            guard let self else { return }
            UserDefaults.standard.set(x / self.worldWidth, forKey: self.anchorDefaultsKey)
        }
        model.mouseProvider = { [weak self] in
            self?.mouseInViewCoords()
        }

        // .nonactivatingPanel: interacting with the charm never steals focus
        // from whatever app the user is working in.
        panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        sentToBack = UserDefaults.standard.bool(forKey: sentToBackDefaultsKey)
        panel.level = sentToBack ? Self.backLevel : .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = false
        panel.becomesKeyOnlyIfNeeded = true
        // starts click-through; the hit-test timer flips this when the cursor is over the charm
        panel.ignoresMouseEvents = true

        hosting = CharmHostingView(rootView: CharmView(model: model, zoom: charmZoom))
        hosting.menuProvider = { [weak self] in
            self?.buildMenu(context: true) ?? NSMenu()
        }
        panel.contentView = hosting
        panel.orderFrontRegardless()
    }

    // MARK: - Tailoring (cord length + charm size)

    /// Settings' cord-length slider lands here: retune the live rope. The
    /// constraint solver grows or shrinks the cord smoothly in place.
    func applyCordScale(_ s: Double) {
        cordScale = s
        UserDefaults.standard.set(s, forKey: cordScaleDefaultsKey)
        model.setSegmentScale(s)
    }

    /// Settings' charm-size slider: re-zoom the drawing and resize the
    /// model's world so the anchor keeps its place on the actual screen.
    func applyCharmZoom(_ z: Double) {
        let fraction = model.anchorX / worldWidth  // before the zoom moves
        charmZoom = z
        UserDefaults.standard.set(z, forKey: charmZoomDefaultsKey)
        model.setWorld(viewWidth: worldWidth, keepFraction: fraction)
        hosting.rootView = CharmView(model: model, zoom: charmZoom)
    }

    /// Re-span the chosen display (or the main one while it is away) after
    /// a display change or a new choice; the charm keeps its fractional
    /// position along the top edge.
    private func repositionPanel() {
        model.photoRitual.close()
        guard let screen = HangDisplay.resolve() else { return }
        hangScreenFrame = screen.frame
        let frame = NSRect(
            x: screen.frame.minX,
            y: screen.frame.maxY - panelHeight,
            width: screen.frame.width,
            height: panelHeight
        )
        guard panel.frame != frame else { return }
        let fraction = model.anchorX / worldWidth  // before the resize
        panel.setFrame(frame, display: true)
        model.setWorld(viewWidth: frame.width / charmZoom, keepFraction: fraction)
    }

    // MARK: - Coordinate mapping

    /// Cursor position in the model's coordinates (origin top-left, y down,
    /// pre-zoom units — the same space the physics runs in), or nil when the
    /// cursor is on another screen.
    private func mouseInViewCoords() -> CGPoint? {
        let mouse = NSEvent.mouseLocation
        let f = panel.frame
        guard hangScreenFrame.contains(mouse) else { return nil }
        return CGPoint(x: (mouse.x - f.minX) / charmZoom,
                       y: (f.maxY - mouse.y) / charmZoom)
    }

    // MARK: - Click-through management

    /// The panel spans the whole top of the screen, but it must only swallow
    /// clicks that land on the charm itself. NSWindow has no per-pixel hit
    /// testing, so we poll the cursor (NSEvent.mouseLocation needs no
    /// permissions) and toggle ignoresMouseEvents.
    private func startHitTesting() {
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            var overCharm: Bool
            if self.model.isDragging {
                overCharm = true  // never go transparent mid-drag
            } else if let m = self.mouseInViewCoords() {
                // hot zone centered on the charm body hanging below the rope end
                let end = self.model.endPoint
                let a = self.model.endAngle
                let off = CharmView.hangOffset(for: self.model.charm)
                let cx = end.x + off * sin(a), cy = end.y + off * cos(a)
                let r = CharmView.charmSize / 2 + 10
                overCharm = self.model.charm.isPhotoCharm ? self.model.photoHit(m) : (abs(m.x - cx) < r && abs(m.y - cy) < r)
                // Sent to back, the charm may be covered by someone's window;
                // a covered charm must not flip the cursor or swallow the
                // click meant for the window above it. The window server
                // answers which window is really frontmost at the point.
                if overCharm, self.sentToBack {
                    let front = NSWindow.windowNumber(
                        at: NSEvent.mouseLocation, belowWindowWithWindowNumber: 0)
                    overCharm = front == self.panel.windowNumber
                }
            } else {
                overCharm = false
            }
            if self.panel.ignoresMouseEvents == overCharm {
                self.panel.ignoresMouseEvents = !overCharm
                if ProcessInfo.processInfo.environment["LUCKYDANGLE_CURSOR_DEBUG"] != nil {
                    NSLog("LDCUR poll overCharm=%d", overCharm ? 1 : 0)
                }
                // leaving the charm: the SwiftUI hover's .ended may not fire
                // once the panel stops receiving events, so restore here
                if !overCharm, !self.model.isDragging {
                    NSCursor.arrow.set()
                }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        hitTestTimer = t
    }

    // MARK: - Menus

    /// One factory for both the status-item menu and the charm's context menu
    /// (an NSMenu instance can only be attached in one place at a time).
    /// Quick actions only — anything you'd browse or configure lives in the
    /// settings window, and the wording here matches it.
    private func buildMenu(context: Bool) -> NSMenu {
        let menu = NSMenu()

        // "Undangle" is the decided wording (see PROJECT.md). setShortcut
        // displays whatever the user has recorded; the global trigger itself
        // is KeyboardShortcuts' event handler.
        let dangle = NSMenuItem(
            title: model.isDangled ? "Undangle" : "Dangle",
            action: #selector(toggleDangle),
            keyEquivalent: ""
        )
        // buildMenu only ever runs on the main thread; assumeIsolated bridges
        // to the library's @MainActor annotation without annotating this class.
        MainActor.assumeIsolated {
            dangle.setShortcut(for: .toggleDangle)
        }
        dangle.target = self
        menu.addItem(dangle)

        // One ritual slot for every charm, sharing one shortcut: flick by
        // default, the wish eyes for the daruma, a fresh garland for the
        // nimbu-mirchi.
        let ritual = NSMenuItem(title: ritualMenuTitle, action: #selector(performRitual), keyEquivalent: "")
        MainActor.assumeIsolated {
            ritual.setShortcut(for: .flickCharm)
        }
        ritual.target = self
        menu.addItem(ritual)

        // The third slot: depth. Behind every window over the desktop, or in
        // front of everything — the title flips like Dangle/Undangle.
        let depth = NSMenuItem(
            title: sentToBack ? "Bring to front" : "Send to back",
            action: #selector(toggleDepth),
            keyEquivalent: ""
        )
        MainActor.assumeIsolated {
            depth.setShortcut(for: .toggleDepth)
        }
        depth.target = self
        menu.addItem(depth)

        // The fourth slot only exists with a second display attached. With
        // exactly two it is one click — "Hang from LG UltraFine" — naming
        // wherever the charm is not; with more it opens into a list.
        let displays = HangDisplay.options
        let hangingFrom = HangDisplay.selectedID
        if displays.count == 2, let other = displays.first(where: { $0.id != hangingFrom }) {
            let name = other.id.isEmpty
                ? HangDisplay.mainScreen?.localizedName ?? other.name : other.name
            let move = NSMenuItem(title: "Hang from \(name)",
                                  action: #selector(selectHangDisplay(_:)), keyEquivalent: "")
            move.target = self
            move.representedObject = other.id
            menu.addItem(move)
        } else if displays.count > 2 {
            let hang = NSMenuItem(title: "Hang from", action: nil, keyEquivalent: "")
            let hangMenu = NSMenu()
            for d in displays {
                let item = NSMenuItem(title: d.name,
                                      action: #selector(selectHangDisplay(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = d.id
                item.state = d.id == hangingFrom ? .on : .off
                hangMenu.addItem(item)
            }
            hang.submenu = hangMenu
            menu.addItem(hang)
        }

        menu.addItem(.separator())

        // One voice for the whole menu (Karthik, Aug 7): every item is a
        // verb phrase — Undangle, Give it a flick, Choose a charm, Open the
        // gallery, Open settings, Quit. No HIG ellipses; the museum speaks
        // plainly.
        let charm = NSMenuItem(title: "Choose a charm", action: nil, keyEquivalent: "")
        let charmMenu = NSMenu()
        for c in Charm.allCases {
            let item = NSMenuItem(
                title: c.plaqueName,
                action: #selector(selectCharm(_:)),
                keyEquivalent: ""
            )
            if let glyph = c.menuBarGlyph {
                item.title = "\(glyph) \(c.plaqueName)"
            } else {
                // drawn charm: its own artwork stands in for the emoji
                item.image = Self.drawnCharmIcon(for: c, height: 16)
            }
            item.target = self
            item.representedObject = c
            item.state = model.charm == c ? .on : .off
            charmMenu.addItem(item)
        }
        charm.submenu = charmMenu
        menu.addItem(charm)

        let gallery = NSMenuItem(title: "Open the gallery", action: #selector(openGallery), keyEquivalent: "")
        gallery.target = self
        menu.addItem(gallery)

        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Open settings", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
#if !LUCKYDANGLE_MAS
        // Only the packaged app has an updater (and only it can be updated);
        // the item keeps the menu's plain verb voice.
        if let updater = updaterController {
            let update = NSMenuItem(
                title: "Check for updates",
                action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)),
                keyEquivalent: ""
            )
            // macOS supplies icons for the standard selectors around it
            // (settings, quit); Sparkle's selector gets none, which left this
            // the only bare item in the group.
            update.image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath",
                                   accessibilityDescription: "Check for updates")
            update.target = updater
            menu.addItem(update)
        }
#endif
        menu.addItem(withTitle: "Quit Lucky Dangle", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        applyStatusGlyph(model.charm)
        statusItem.menu = buildMenu(context: false)
    }

    /// Emoji charms show their glyph as the status title; drawn charms show
    /// their own artwork rendered to an image.
    private func applyStatusGlyph(_ c: Charm) {
        guard let button = statusItem.button else { return }
        if let glyph = c.menuBarGlyph {
            button.title = glyph
            button.image = nil
        } else {
            button.title = ""
            button.image = Self.drawnCharmIcon(for: c, height: 18)
        }
    }

    /// Renders a drawn charm's view to a menu-sized NSImage (offscreen
    /// hosting view, same trick as the preview renderers).
    private static var iconCache: [String: NSImage] = [:]
    static func drawnCharmIcon(for c: Charm, height: CGFloat) -> NSImage? {
        // the daruma's icon shows its eye state, so the state joins the key
        // stateful charms join their state to the cache key
        var eyes = c == .daruma ? UserDefaults.standard.integer(forKey: "darumaEyes") : 0
        if c == .drishti { eyes = DrishtiBommaiView.currentIndex }
        let key = "\(c.rawValue)-\(eyes)-\(height)" + (c == .snowGlobe ? UserDefaults.standard.string(forKey: "snowGlobeScene") ?? "" : "") + (c == .locket ? "-" + PhotoCharmStore.shared.locketDesign.rawValue : "")
        if let cached = iconCache[key] { return cached }
        let canvas: CGSize
        let root: AnyView
        switch c {
        case .nazar:
            canvas = NazarView.size
            root = AnyView(NazarView())
        case .drishti:
            canvas = DrishtiBommaiView.size
            root = AnyView(DrishtiBommaiView())
        case .daruma:
            canvas = DarumaView.size
            root = AnyView(DarumaView())
        case .hamsa:
            canvas = HamsaView.size
            root = AnyView(HamsaView())
        case .manekiNeko:
            canvas = ManekiNekoView.size
            root = AnyView(ManekiNekoView())
        case .horseshoe:
            canvas = HorseshoeView.size
            root = AnyView(HorseshoeView())
        case .scarab:
            canvas = ScarabView.size
            root = AnyView(ScarabView())
        case .ghanta:
            canvas = GhantaView.size
            root = AnyView(GhantaView())
        case .chineseKnot:
            canvas = ChineseKnotView.size
            root = AnyView(ChineseKnotView())
        case .photoPrint:
            // Crop the assembly's transparent side margins, then use the same
            // paper, sample photograph and silver clip as the charm itself.
            canvas = CGSize(width: 84, height: 120)
            root = AnyView(PhotoCharmView(charm: .photoPrint, state: PhotoRitualState(), generic: true)
                .frame(width: 84, height: 120).clipped())
        case .locket:
            canvas = CGSize(width: 96, height: 96)
            root = AnyView(Image(nsImage: PhotoCharmView.lid(for: PhotoCharmStore.shared.locketDesign) ?? NSImage()).resizable().frame(width: 96, height: 96))
        case .mistletoe:
            canvas = MistletoeView.size
            root = AnyView(MistletoeView())
        case .snowGlobe:
            canvas = SnowGlobeView.size
            root = AnyView(SnowGlobeView())
        case .himmeli:
            canvas = HimmeliView.size
            root = AnyView(HimmeliView())
        default:
            return nil
        }
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: canvas)
        hosting.layoutSubtreeIfNeeded()
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            return nil
        }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        let image = NSImage(size: NSSize(width: canvas.width / canvas.height * height,
                                        height: height))
        image.addRepresentation(rep)
        iconCache[key] = image
        return image
    }

    @objc private func openSettings() {
        showSettings(tab: .general)
    }

    @objc private func openGallery() {
        showSettings(tab: .gallery)
    }

    private func showSettings(tab: SettingsWindowView.Tab) {
        let root = SettingsWindowView(
            model: model,
            onCharmChange: { [weak self] in self?.applyCharm($0) },
            onPosition: { [weak self] fraction in
                guard let self else { return }
                self.model.hang(atFraction: fraction, viewWidth: self.worldWidth)
            },
            onRitual: { [weak self] in self?.performGalleryRitual(for: $0) },
            onCordScale: { [weak self] in self?.applyCordScale($0) },
            onCharmZoom: { [weak self] in self?.applyCharmZoom($0) },
            onHangDisplay: { [weak self] in self?.applyHangDisplay($0) },
            initialTab: tab
        )
        let isFirstOpen = settingsWindow == nil
        if isFirstOpen {
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                                  backing: .buffered, defer: false)
            window.title = "Lucky Dangle"
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        // Fresh content on every open: lands on the requested tab, and the
        // gallery charms replay their drop-in.
        settingsWindow?.contentViewController = NSHostingController(rootView: root)
        if isFirstOpen { settingsWindow?.center() }
        settingsWindow?.makeKeyAndOrderFront(nil)
        // an .accessory app isn't frontmost by default; without this the
        // window would open behind whatever the user is working in
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Send to back / bring to front: one slot, the title flips with the
    /// state, same pattern as Dangle/Undangle.
    @objc private func toggleDepth() {
        sentToBack.toggle()
        UserDefaults.standard.set(sentToBack, forKey: sentToBackDefaultsKey)
        panel.level = sentToBack ? Self.backLevel : .statusBar
        if !sentToBack { panel.orderFrontRegardless() }
        statusItem.menu = buildMenu(context: false)
    }

    @objc private func selectHangDisplay(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        applyHangDisplay(id)
    }

    /// Single path for the display choice (menu and Settings both land
    /// here). A hanging charm travels the way it arrives: pulled up off the
    /// old screen, dropped in on the new one — the panel never moves with a
    /// charm in it, so the rope is never yanked sideways.
    func applyHangDisplay(_ id: String) {
        guard id != HangDisplay.selectedID else { return }
        UserDefaults.standard.set(id, forKey: HangDisplay.defaultsKey)
        statusItem.menu = buildMenu(context: false)
        guard model.isDangled else {
            repositionPanel()
            return
        }
        model.setDangled(false)
        // the pull-up clears the top edge in about half a second
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self else { return }
            self.repositionPanel()
            // Undangled by hand mid-journey: it stays away, on the new screen.
            let wanted = UserDefaults.standard.object(forKey: self.dangledDefaultsKey) as? Bool ?? true
            if wanted, !self.model.isDangled { self.model.setDangled(true) }
        }
    }

    @objc private func toggleDangle() {
        model.setDangled(!model.isDangled)
        UserDefaults.standard.set(model.isDangled, forKey: dangledDefaultsKey)
        // rebuild so the item retitles Dangle ↔ Undangle
        statusItem.menu = buildMenu(context: false)
    }

    /// Cycle the daruma's eyes: blank → wish made → wish granted → blank.
    @objc private func advanceDarumaEyes() {
        let d = UserDefaults.standard
        let eyes = d.integer(forKey: "darumaEyes")
        d.set(eyes >= 2 ? 0 : eyes + 1, forKey: "darumaEyes")
        // eyes appear in the menu-bar artwork too — re-render it
        Self.iconCache = Self.iconCache.filter { !$0.key.hasPrefix(Charm.daruma.rawValue) }
        applyStatusGlyph(model.charm)
        statusItem.menu = buildMenu(context: false)
        // No flick here: painting an eye is the whole ritual (matches the
        // website — two motions at once read as noise, Karthik Aug 11).
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        // A flick on a hidden charm does nothing visible; the daruma's wish
        // and the fresh garland work regardless (the garland re-summons).
        if menuItem.action == #selector(performRitual) {
            switch model.charm {
            case .daruma, .nimbuMirchi: return true
            default: return model.isDangled
            }
        }
        return true
    }

    @objc private func selectCharm(_ sender: NSMenuItem) {
        guard let c = sender.representedObject as? Charm else { return }
        if c.isPhotoCharm && PhotoCharmStore.shared.record(c) == nil {
            showSettings(tab: .gallery)
            return
        }
        applyCharm(c)
    }

    /// Single path for charm changes (menu and Collection pane both land here).
    private func applyCharm(_ c: Charm) {
        model.charm = c
        UserDefaults.standard.set(c.rawValue, forKey: charmDefaultsKey)
        applyStatusGlyph(c)
        // rebuild so the checkmark follows the selection
        statusItem.menu = buildMenu(context: false)
    }
}
