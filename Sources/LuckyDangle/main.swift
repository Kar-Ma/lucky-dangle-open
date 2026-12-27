import AppKit
import SwiftUI

let app = NSApplication.shared

// Debug aid: LUCKYDANGLE_RENDER_PREVIEW=/path/out.png renders the illustrated
// charm to a PNG and exits, so artwork can be checked without launching the app.
// Draws via an offscreen NSHostingView; needs NSApplication to exist first.
if let out = ProcessInfo.processInfo.environment["LUCKYDANGLE_RENDER_PREVIEW"] {
    // LUCKYDANGLE_PREVIEW_CHARM=nazar|hamsa|drishti switches to that charm +
    // its bead stack; default stays the illustrated garland.
    let root: AnyView
    switch ProcessInfo.processInfo.environment["LUCKYDANGLE_PREVIEW_CHARM"] {
    case "photo-print-icon":
        root = AnyView(Image(nsImage: AppDelegate.drawnCharmIcon(for: .photoPrint, height: 18) ?? NSImage()).padding(8))
    case "photo-print", "locket":
        let charm: Charm = ProcessInfo.processInfo.environment["LUCKYDANGLE_PREVIEW_CHARM"] == "locket" ? .locket : .photoPrint
        let state = PhotoRitualState()
        let angle = Double(ProcessInfo.processInfo.environment["LUCKYDANGLE_LOCKET_ANGLE"] ?? "0") ?? 0
        let design = LocketDesign(rawValue: ProcessInfo.processInfo.environment["LUCKYDANGLE_LOCKET_DESIGN"] ?? "heart") ?? .heart
        let sample = ProcessInfo.processInfo.environment["LUCKYDANGLE_PHOTO_SAMPLE"].flatMap { try? PhotoImport.read(URL(fileURLWithPath: $0)) }
        let photo = sample.map { PhotoImport.cropped($0.image, crop: PhotoCrop()) }
        root = AnyView(PhotoCharmView(charm: charm, state: state, previewImage: photo, previewNote: "our little world", previewDesign: design, fixedAngle: angle).padding(25))
    case "snow-globe":
        let rope = RopeModel(anchorX: 104, viewWidth: 208)
        rope.charm = .snowGlobe
        rope.setDangled(true)
        rope.advance(seconds: 8)
        if let value = ProcessInfo.processInfo.environment["LUCKYDANGLE_SNOW_ELAPSED"],
           let seconds = Double(value) {
            rope.snowfall.blizzard()
            for frame in 0...Int(min(30, max(0, seconds)) * 60) {
                rope.snowfall.update(now: Double(frame) / 60, point: rope.endPoint, angle: rope.endAngle)
            }
        }
        root = AnyView(CharmView(model: rope).frame(width: 208, height: 264))
    case "nazar": root = AnyView(DressedCharmPreview.nazar.padding(20))
    case "hamsa": root = AnyView(DressedCharmPreview.hamsa.padding(20))
    case "ghanta":
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_GHANTA_RING"] != nil {
            GhantaView.beginRing()
            Thread.sleep(forTimeInterval: 0.12)
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(GhantaView()),
            small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.lacquerRed),
            contentY: 121,
            attachOffset: GhantaView.size.height * (0.5 - CharmView.ghantaAttach)
        ).padding(20))
    case "chinese-knot":
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_KNOT_CINCH"] != nil {
            ChineseKnotView.beginCinch()
            Thread.sleep(forTimeInterval: 0.18)
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(ChineseKnotView()),
            small: AnyView(GlassBeadView.lacquerRed), big: AnyView(GlassBeadView.gold),
            contentY: 121,
            attachOffset: ChineseKnotView.size.height * (0.5 - CharmView.chineseKnotAttach)
        ).padding(20))
    case "himmeli":
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_HIMMELI_TURN"] != nil {
            HimmeliView.beginTurn()
            Thread.sleep(forTimeInterval: 1.15)
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(HimmeliView()),
            small: AnyView(EmptyView()), big: AnyView(EmptyView()),
            contentY: 121,
            attachOffset: HimmeliView.size.height * (0.5 - CharmView.himmeliAttach)
        ).padding(20))
    case "daruma":
        // LUCKYDANGLE_DARUMA_EYES=0|1|2 previews the eye-painting states
        if let raw = ProcessInfo.processInfo.environment["LUCKYDANGLE_DARUMA_EYES"],
           let n = Int(raw) {
            UserDefaults.standard.set(n, forKey: "darumaEyes")
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(DarumaView()),
            small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.white), contentY: 126,
            attachOffset: DarumaView.size.height * (0.5 - CharmView.darumaAttach)
        ).padding(20))
    case "drishti":
        root = AnyView(DressedCharmPreview(
            content: AnyView(DrishtiBommaiView()),
            small: AnyView(GlassBeadView.gold), big: AnyView(StripedBeadView()), raise: 4, contentY: 121,
            attachOffset: DrishtiBommaiView.size.height * (0.5 - CharmView.drishtiAttach)
        ).padding(20))
    case "horseshoe":
        root = AnyView(DressedCharmPreview(
            content: AnyView(HorseshoeView()),
            small: AnyView(HexNutView()), big: AnyView(HorseHeadBeadView()),
            bigSize: 20, contentY: 124,
            attachOffset: HorseshoeView.size.height * (0.5 - CharmView.horseshoeAttach)
        ).padding(20))
    case "custom":
        // LUCKYDANGLE_CUSTOM_EMOJI=🦆 previews any glyph in the custom slot
        if let g = ProcessInfo.processInfo.environment["LUCKYDANGLE_CUSTOM_EMOJI"] {
            Charm.customGlyph = g
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(EmojiOnCord(emoji: Charm.customGlyph)),
            small: AnyView(GlassBeadView.white),
            big: AnyView(EmojiBeadView(glyph: Charm.customGlyph)), bigSize: 14
        ).padding(20))
    case "scarab":
        // LUCKYDANGLE_SCARAB_FLARE=1 starts the wing flare and renders
        // mid-spread, so the layered animation can be checked headlessly.
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_SCARAB_FLARE"] != nil {
            ScarabView.beginFlare()
            Thread.sleep(forTimeInterval: 1.0)
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(ScarabView()),
            small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.faience),
            raise: 4, contentY: 122,
            attachOffset: ScarabView.size.height * (0.5 - CharmView.scarabAttach)
        ).padding(20))
    case "maneki":
        // LUCKYDANGLE_MANEKI_WAVE=1 starts the beckoning wave and renders
        // mid-stroke, so the arm rotation can be checked without the app.
        if ProcessInfo.processInfo.environment["LUCKYDANGLE_MANEKI_WAVE"] != nil {
            ManekiNekoView.beginWave()
            Thread.sleep(forTimeInterval: 0.15)
        }
        root = AnyView(DressedCharmPreview(
            content: AnyView(ManekiNekoView()),
            small: AnyView(GlassBeadView.gold), big: AnyView(GlassBeadView.lacquerRed), raise: 4, contentY: 121,
            attachOffset: ManekiNekoView.size.height * (0.5 - CharmView.manekiAttach)
        ).padding(20))
    default: root = AnyView(SpriteGarlandPreview().padding(20))
    }
    // The cacheDisplay path below skips CA-filter effects (saturation,
    // hueRotation — the wilt grade vanishes), so age-forced renders go
    // through ImageRenderer, which rasterizes them faithfully.
    if ProcessInfo.processInfo.environment["LUCKYDANGLE_GARLAND_AGE_DAYS"] != nil ||
       ["photo-print", "locket", "snow-globe"].contains(ProcessInfo.processInfo.environment["LUCKYDANGLE_PREVIEW_CHARM"] ?? "") {
        // top-level code here isn't statically MainActor, but we ARE on the
        // main thread at process start
        MainActor.assumeIsolated {
            let renderer = ImageRenderer(content: root)
            renderer.scale = 2
            if let cg = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: cg)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: out))
                    print("wrote \(out)")
                    exit(0)
                }
            }
            print("render failed")
            exit(1)
        }
    }
    let hosting = NSHostingView(rootView: root)
    let size = NSSize(
        width: SpriteGarlandPreview.size.width + 40,
        height: SpriteGarlandPreview.size.height + 40
    )
    hosting.frame = NSRect(origin: .zero, size: size)
    hosting.layoutSubtreeIfNeeded()
    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        print("render failed"); exit(1)
    }
    hosting.cacheDisplay(in: hosting.bounds, to: rep)
    if let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
        exit(0)
    }
    print("render failed")
    exit(1)
}
// Build aid: LUCKYDANGLE_RENDER_DMGBG=/path/base.png renders the DMG window
// background at 1x, plus base@2x.png beside it (ImageRenderer draws static
// art deterministically at both scales; tiffutil packs them for Finder).
if let out = ProcessInfo.processInfo.environment["LUCKYDANGLE_RENDER_DMGBG"] {
    MainActor.assumeIsolated {
        for scale in [1.0, 2.0] {
            let renderer = ImageRenderer(content: DMGBackgroundView())
            renderer.scale = scale
            guard let cg = renderer.cgImage else { print("render failed"); exit(1) }
            let rep = NSBitmapImageRep(cgImage: cg)
            guard let png = rep.representation(using: .png, properties: [:]) else {
                print("render failed"); exit(1)
            }
            let path = scale == 1 ? out
                : out.replacingOccurrences(of: ".png", with: "@2x.png")
            try? png.write(to: URL(fileURLWithPath: path))
            print("wrote \(path)")
        }
        exit(0)
    }
}

// Debug aid: LUCKYDANGLE_RENDER_ICON=/path/out.png renders the 1024×1024 app
// icon composition to a PNG (scripts/make-icon.sh turns it into AppIcon.icns).
if let out = ProcessInfo.processInfo.environment["LUCKYDANGLE_RENDER_ICON"] {
    let hosting = NSHostingView(rootView: AppIconView())
    hosting.appearance = NSAppearance(named: .aqua)
    hosting.frame = NSRect(x: 0, y: 0, width: AppIconView.canvas, height: AppIconView.canvas)
    hosting.layoutSubtreeIfNeeded()
    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        print("render failed"); exit(1)
    }
    hosting.cacheDisplay(in: hosting.bounds, to: rep)
    if let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
        exit(0)
    }
    print("render failed")
    exit(1)
}

// Launch-asset aid: renders one frame of the square Product Hunt thumbnail.
// The export script varies the angle and assembles the frames into a subtle,
// seamless GIF; the shipped app icon remains unchanged.
if let out = ProcessInfo.processInfo.environment["LUCKYDANGLE_RENDER_PRODUCT_HUNT_ICON"] {
    let angle = Double(ProcessInfo.processInfo.environment["LUCKYDANGLE_PRODUCT_HUNT_ANGLE"] ?? "0") ?? 0
    let hosting = NSHostingView(rootView: ProductHuntIconView(angleDegrees: angle))
    hosting.appearance = NSAppearance(named: .aqua)
    hosting.frame = NSRect(
        x: 0,
        y: 0,
        width: ProductHuntIconView.canvas,
        height: ProductHuntIconView.canvas
    )
    hosting.layoutSubtreeIfNeeded()
    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        print("render failed"); exit(1)
    }
    hosting.cacheDisplay(in: hosting.bounds, to: rep)
    if let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
        exit(0)
    }
    print("render failed")
    exit(1)
}

// Debug aid: LUCKYDANGLE_RENDER_SETTINGS=/path/out.png renders the settings
// window to a PNG (the mini dangle stays blank offscreen — it needs a live
// window) so the pane design can be checked without launching the app.
if let out = ProcessInfo.processInfo.environment["LUCKYDANGLE_RENDER_SETTINGS"] {
    let model = RopeModel(anchorX: 500, viewWidth: 1000)
    if let raw = ProcessInfo.processInfo.environment["LUCKYDANGLE_SETTINGS_CHARM"],
       let charm = Charm(rawValue: raw) {
        model.charm = charm
    }
    let tab: SettingsWindowView.Tab
    switch ProcessInfo.processInfo.environment["LUCKYDANGLE_SETTINGS_TAB"] {
    case "general": tab = .general
    case "about": tab = .about
    default: tab = .gallery
    }
    let hosting = NSHostingView(rootView: SettingsWindowView(
        model: model, onCharmChange: { model.charm = $0 }, onPosition: { _ in },
        initialTab: tab
    ))
    // offscreen views have no appearance context; without one, dynamic
    // colors (secondary labels, hairlines) render as clear
    hosting.appearance = NSAppearance(named: .aqua)
    hosting.frame = NSRect(x: 0, y: 0, width: 840, height: 700)
    hosting.layoutSubtreeIfNeeded()
    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        print("render failed"); exit(1)
    }
    hosting.cacheDisplay(in: hosting.bounds, to: rep)
    if let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
        exit(0)
    }
    print("render failed")
    exit(1)
}

// Debug aid: LUCKYDANGLE_PHYSICS_TEST=1 runs the dangle/undangle cycle headlessly
// and prints the charm's trajectory, since the overlay is hard to screenshot.
if ProcessInfo.processInfo.environment["LUCKYDANGLE_PHYSICS_TEST"] != nil {
    let m = RopeModel(anchorX: 500, viewWidth: 1000)
    print(String(format: "born:       anchorY %7.1f  charmY %7.1f", m.anchorY, m.endPoint.y))
    for phase in ["drop", "hide"] {
        m.setDangled(phase == "drop")
        var t = 0.0
        while t < (phase == "hide" ? 6.0 : 1.5) {
            m.advance(seconds: 0.1)
            t += 0.1
            print(String(format: "%@  t=%.1f: anchorY %7.1f  charmX %7.1f  charmY %7.1f", phase, t, m.anchorY, m.endPoint.x, m.endPoint.y))
        }
    }
    exit(0)
}

let delegate = AppDelegate()
app.delegate = delegate
// .accessory = menu bar only, no Dock icon
app.setActivationPolicy(.accessory)
app.run()
