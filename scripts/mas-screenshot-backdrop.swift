#!/usr/bin/env swift
// A clean stage for the Mac App Store screenshots (STORES.md C8).
//
//   scripts/mas-screenshot-backdrop.swift &      # covers every window with the site's night blue
//   scripts/mas-screenshot-backdrop.swift --above-dock &   # ...and the Dock (charm-only shots)
//   scripts/mas-screenshots.sh shot 1-hero       # capture + fit to 2880×1800 into dist/mas/screenshots
//   pkill -f mas-screenshot-backdrop             # stage off, the desktop is back
//
// The backdrop sits at the normal window level: it hides whatever else is
// open, while the charm (status-bar level), the menu bar and a Settings
// window opened afterwards all stay in front of it. It ignores the mouse,
// so grabbing the charm works as usual.
import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

// --above-dock: sit between the Dock (level 20) and the menu bar (24), so the
// Dock disappears too. Only for charm-alone shots: a Settings window lives at
// the normal level and would be covered.
let aboveDock = CommandLine.arguments.contains("--above-dock")

var windows: [NSWindow] = []
for screen in NSScreen.screens {
    let w = NSWindow(contentRect: screen.frame, styleMask: .borderless,
                     backing: .buffered, defer: false, screen: screen)
    w.level = aboveDock ? NSWindow.Level(rawValue: 22) : .normal
    w.ignoresMouseEvents = true
    w.collectionBehavior = [.canJoinAllSpaces, .stationary]
    w.isReleasedWhenClosed = false

    // the landing page's night blue, lit from the top right where the charm hangs
    let view = NSView(frame: screen.frame)
    view.wantsLayer = true
    let g = CAGradientLayer()
    g.type = .radial
    g.colors = [NSColor(srgbRed: 0.03, green: 0.17, blue: 0.52, alpha: 1).cgColor,
                NSColor(srgbRed: 0.00, green: 0.10, blue: 0.37, alpha: 1).cgColor,
                NSColor(srgbRed: 0.00, green: 0.06, blue: 0.25, alpha: 1).cgColor]
    g.locations = [0, 0.55, 1]
    g.startPoint = CGPoint(x: 0.8, y: 1.0)
    g.endPoint = CGPoint(x: -0.2, y: -0.4)
    g.frame = view.bounds
    view.layer = g
    w.contentView = view
    w.orderFrontRegardless()
    windows.append(w)
}
app.run()
