import AppKit
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

extension KeyboardShortcuts.Name {
    /// ⌃D / ⌃S until the user records their own in Settings; the library
    /// persists the choice and re-registers it across launches. Karthik chose
    /// the short chords (Aug 11) knowing they shadow the terminal's ⌃D (EOF)
    /// and ⌃S (pause) — both recordable away in Settings.
    static let toggleDangle = Self("toggleDangle", default: .init(.d, modifiers: [.control]))
    static let flickCharm = Self("flickCharm", default: .init(.s, modifiers: [.control]))
    /// ⌃A joined the family Aug 14 (user request) — until then depth had no
    /// default, sending the charm behind your windows being opt-in.
    static let toggleDepth = Self("toggleDepth", default: .init(.a, modifiers: [.control]))
}

// MARK: - Window

/// The settings window: Gallery (the charm museum), General (shortcuts,
/// position, rituals), About.
struct SettingsWindowView: View {
    @ObservedObject var model: RopeModel
    let onCharmChange: (Charm) -> Void
    let onPosition: (Double) -> Void
    /// Gallery ritual buttons report here for the global half of a ritual
    /// (defaults, static animations, menu-bar icon — AppDelegate's business).
    let onRitual: (Charm) -> Void
    /// The tailoring sliders (cord length, charm size) report live values.
    let onCordScale: (Double) -> Void
    let onCharmZoom: (Double) -> Void
    /// The "Hang from" choice: "" for the main display, else a display UUID.
    let onHangDisplay: (String) -> Void

    @State private var tab: Tab

    init(model: RopeModel,
         onCharmChange: @escaping (Charm) -> Void,
         onPosition: @escaping (Double) -> Void,
         onRitual: @escaping (Charm) -> Void = { _ in },
         onCordScale: @escaping (Double) -> Void = { _ in },
         onCharmZoom: @escaping (Double) -> Void = { _ in },
         onHangDisplay: @escaping (String) -> Void = { _ in },
         initialTab: Tab = .gallery) {
        self.model = model
        self.onCharmChange = onCharmChange
        self.onPosition = onPosition
        self.onRitual = onRitual
        self.onCordScale = onCordScale
        self.onCharmZoom = onCharmZoom
        self.onHangDisplay = onHangDisplay
        _tab = State(initialValue: initialTab)
    }

    enum Tab: String, CaseIterable {
        case gallery = "Gallery"
        case general = "General"
        case about = "About"

        var icon: String {
            switch self {
            case .gallery: return "building.columns"
            case .general: return "gearshape"
            case .about: return "info.circle"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            Group {
                switch tab {
                case .gallery: GalleryPane(model: model, onCharmChange: onCharmChange,
                                           onRitual: onRitual)
                case .general: GeneralPane(onPosition: onPosition,
                                           onCordScale: onCordScale,
                                           onCharmZoom: onCharmZoom,
                                           onHangDisplay: onHangDisplay)
                case .about: AboutPane()
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 840, height: 700)
    }

    private var tabBar: some View {
        // centered, per the macOS settings-window convention
        HStack(spacing: 4) {
            Spacer()
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    tab = t
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon).font(.system(size: 16))
                        Text(t.rawValue).font(.system(size: 11.5))
                    }
                    .frame(width: 80, height: 46)
                    .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tab == t ? Color.accentColor.opacity(0.15) : .clear)
                )
                .foregroundStyle(tab == t ? Color.accentColor : Color.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

// MARK: - Gallery

/// The museum floor: each charm hangs live — real rope, idle sway — inside its
/// own card, like looking through gallery windows. Lore reads beneath.
private struct GalleryPane: View {
    @ObservedObject var model: RopeModel
    let onCharmChange: (Charm) -> Void
    let onRitual: (Charm) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("seenNewGalleryCharms") private var seenNewCharms = ""
    @AppStorage("snowGlobeScene") private var snowScene = GlobeScene.cabin
    @State private var photoEditing: Charm?
    @ObservedObject private var photos = PhotoCharmStore.shared
    @State private var emojiText = ""
    @State private var pickerHovered = false
    @FocusState private var emojiFieldFocused: Bool
    /// Each card's MiniDangle deposits its rope model here so the card's
    /// ritual button can flick or re-drop that exact miniature.
    @State private var minis = MiniRegistry()
    /// Bumped after a ritual so state-titled buttons (the daruma) re-read.
    @State private var ritualNonce = 0

    private let columns = [
        GridItem(.flexible(), spacing: 14, alignment: .top),
        GridItem(.flexible(), spacing: 14, alignment: .top),
        GridItem(.flexible(), spacing: 14, alignment: .top),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Charm.galleryCases, id: \.self) { charm in
                        card(charm)
                    }
                }
                .padding(2)
            }
            Divider().padding(.top, 12)
            HStack {
                Text("A charm from your tradition missing?")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Link("Suggest a dangle",
                     destination: URL(string: "mailto:hello@karthikmahadevan.com?subject=Suggest%20a%20dangle")!)
                    .font(.system(size: 13.5))
            }
            .padding(.top, 10)
        }
    }

    /// One height for every card; short lore leaves air in the hang area (the
    /// text block is bottom-anchored), never a hole under the text.
    private static let cardHeight: CGFloat = 354

    /// The card's ritual control (Karthik, Aug 11 — the website's collection
    /// cards have one, the museum should too): a quiet bordered capsule that
    /// performs the charm's ritual on the card's own miniature.
    private var newBadgeColor: Color {
        colorScheme == .dark ? Color(red: 0.96, green: 0.72, blue: 0.42) : Color(red: 0.60, green: 0.28, blue: 0.055)
    }
    private func isNew(_ charm: Charm) -> Bool {
        Charm.newGalleryCharms.contains(charm) && !seenNewCharms.split(separator: "|").contains(Substring(charm.rawValue))
    }
    private func markSeen(_ charm: Charm) {
        if isNew(charm) { seenNewCharms += charm.rawValue + "|" }
    }
    private func ritualButton(_ charm: Charm) -> some View {
        // reading the nonce ties the button title to ritual state changes
        // (the daruma's narrated cycle) without a second publisher
        let _ = ritualNonce
        return Button {
            markSeen(charm)
            onRitual(charm)  // global half: defaults, animations, menu icon
            // local half: this card's own rope answers
            if let mini = minis.models[charm] {
                switch charm {
                case .nimbuMirchi:
                    // the fresh garland re-drop, in miniature: the dried one
                    // retires first, and the wilt clock resets only as the
                    // fresh one arrives (performGalleryRitual leaves the
                    // refresh to this card so the order holds)
                    mini.setDangled(false)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        GarlandFreshness.refresh()
                        if !mini.isDangled { mini.setDangled(true) }
                    }
                case .mistletoe: mini.kissStarted = ProcessInfo.processInfo.systemUptime
                case .snowGlobe:
                    mini.snowfall.blizzard()
                case .photoPrint, .locket:
                    mini.photoRitual.perform(charm)
                case .daruma, .drishti, .manekiNeko, .scarab, .ghanta, .chineseKnot, .himmeli:
                    break  // the painting/wave/flare is the whole motion
                default:
                    mini.flick()
                }
            }
            ritualNonce += 1
        } label: {
            Text(charm == .locket && minis.models[charm]?.photoRitual.opened == true ? "Close the locket" : charm.shortRitualTitle)
                .font(.system(size: 11.5))
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(Color.primary.opacity(0.04)))
                .overlay(Capsule().stroke(Color.primary.opacity(0.16), lineWidth: 1))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .onHover { $0 ? NSCursor.pointingHand.set() : NSCursor.arrow.set() }
    }

    private func card(_ charm: Charm) -> some View {
        let selected = model.charm == charm
        return VStack(alignment: .leading, spacing: 0) {
            // alignment: .top on the outer frames is load-bearing — without it
            // the scaled hang area gets vertically centered and most of the
            // rope lands above the card, clipped.
            MiniDangle(charm: charm, zoom: 1.15,
                       onModel: { mini in
                           minis.models[charm] = mini
                           if charm.isPhotoCharm { mini.photoRitual.onChange = { ritualNonce += 1 } }
                       })
                .frame(width: 253, height: 200, alignment: .top)
                .frame(maxWidth: .infinity, alignment: .top)
                .clipped()
                .simultaneousGesture(TapGesture().onEnded { markSeen(charm) })

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 7) {
                Text(charm.plaqueName)
                    .font(.system(size: 16, weight: .semibold))
                if charm == .customEmoji {
                    // the origin capsule's slot IS the picker (Karthik's
                    // call — a text field here read as foreign next to the
                    // plaques, and typing did nothing useful anyway)
                    emojiPickerCapsule
                } else if charm == .snowGlobe {
                    Picker("Scene", selection: $snowScene) {
                        ForEach(GlobeScene.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .controlSize(.small)
                    .onChange(of: snowScene) { _, _ in markSeen(charm); onCharmChange(charm) }
                } else if charm.isPhotoCharm {
                    photoPickerCapsule(charm)
                } else {
                    Text(charm.origin)
                        .font(.system(size: 11.5))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                        .foregroundStyle(Color.accentColor)
                }
                Text(charm.lore)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                ritualButton(charm)
                    .padding(.top, 3)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
        .frame(height: Self.cardHeight)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.primary.opacity(selected ? 0.06 : 0.03))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(selected ? Color.accentColor : Color.primary.opacity(0.10),
                        lineWidth: selected ? 2 : 1)
        )
        .overlay(alignment: .topTrailing) {
            if isNew(charm) {
                Text("New").font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(newBadgeColor)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(newBadgeColor.opacity(0.12)))
                    .padding(12).allowsHitTesting(false)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            markSeen(charm)
            if charm.isPhotoCharm && photos.record(charm) == nil { photoEditing = charm }
            else { onCharmChange(charm) }
        }
        .sheet(isPresented: Binding(get: { photoEditing == charm }, set: { if !$0 { photoEditing = nil } })) {
            PhotoCharmEditor(charm: charm, onSaved: { onCharmChange(charm) }, onRemoved: {
                if model.charm == charm { onCharmChange(.nazar) }
            })
        }
    }

    private func photoPickerCapsule(_ charm: Charm) -> some View {
        Button { markSeen(charm); photoEditing = charm } label: {
            HStack(spacing: 4) {
                Image(systemName: photos.record(charm) == nil ? "plus" : "photo")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(photos.record(charm) == nil ? "Add your photo" : "Edit photo")
                    .font(.system(size: 11.5))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.accentColor.opacity(0.14)))
            .overlay(Capsule().stroke(Color.accentColor.opacity(0.35), lineWidth: 1))
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .onHover { $0 ? NSCursor.pointingHand.set() : NSCursor.arrow.set() }
    }

    /// The killer-feature control, dressed as an origin capsule so the card
    /// reads uniform with the rest of the museum: one button that opens the
    /// system emoji palette. The palette needs a text input to deliver into,
    /// so an invisible one-point field underneath receives the pick.
    private var emojiPickerCapsule: some View {
        Button {
            emojiFieldFocused = true
            DispatchQueue.main.async {
                NSApp.orderFrontCharacterPalette(nil)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 9.5, weight: .semibold))
                Text("Pick an emoji")
                    .font(.system(size: 11.5))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.accentColor.opacity(pickerHovered ? 0.28 : 0.14)))
            .overlay(Capsule().stroke(Color.accentColor.opacity(0.35), lineWidth: 1))
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            pickerHovered = hovering
            hovering ? NSCursor.pointingHand.set() : NSCursor.arrow.set()
        }
        .background(
            TextField("", text: $emojiText)
                .textFieldStyle(.plain)
                .focusEffectDisabled()
                .focused($emojiFieldFocused)
                .opacity(0.02)
                .frame(width: 1, height: 1)
                .onChange(of: emojiText) { _, new in
                    guard let e = Charm.firstEmoji(in: new) else { return }
                    emojiText = ""  // reset so every palette pick fires
                    Charm.customGlyph = e
                    onCharmChange(.customEmoji)
                }
        )
    }
}

// MARK: - General

/// Three calm sections: Shortcuts, Position, Rituals. Rituals that need the
/// packaged .app are visible but sleeping, so the finished pane's shape is
/// already decided.
private struct GeneralPane: View {
    let onPosition: (Double) -> Void
    let onCordScale: (Double) -> Void
    let onCharmZoom: (Double) -> Void
    let onHangDisplay: (String) -> Void

    enum HangPosition: String, CaseIterable {
        case left = "Left", center = "Center", right = "Right"

        var fraction: Double {
            switch self {
            case .left: return 0.12
            case .center: return 0.5
            case .right: return 0.88
            }
        }

        init(fraction: Double) {
            self = fraction < 0.35 ? .left : fraction > 0.65 ? .right : .center
        }
    }

    @State private var position: HangPosition
    @State private var hangAtLogin: Bool
    @State private var cordScale: Double
    @State private var charmZoom: Double
    /// The attached displays, refreshed as they come and go. The stored
    /// choice is watched too, so a move made from the menu shows up here.
    @State private var displays = HangDisplay.options
    @AppStorage(HangDisplay.defaultsKey) private var storedDisplay = ""

    /// The authored feel — both sliders' home position.
    private static let defaultScale = 1.0

    /// True when running as LuckyDangle.app; the bare debug binary keeps the
    /// bundle-dependent rituals asleep.
    private let isPackaged = Bundle.main.bundleIdentifier != nil

    init(onPosition: @escaping (Double) -> Void,
         onCordScale: @escaping (Double) -> Void = { _ in },
         onCharmZoom: @escaping (Double) -> Void = { _ in },
         onHangDisplay: @escaping (String) -> Void = { _ in }) {
        self.onPosition = onPosition
        self.onCordScale = onCordScale
        self.onCharmZoom = onCharmZoom
        self.onHangDisplay = onHangDisplay
        let f = UserDefaults.standard.object(forKey: "anchorFraction") as? Double ?? 0.88
        _position = State(initialValue: HangPosition(fraction: f))
        let packaged = Bundle.main.bundleIdentifier != nil
        _hangAtLogin = State(initialValue: packaged && SMAppService.mainApp.status == .enabled)
        _cordScale = State(initialValue:
            UserDefaults.standard.object(forKey: "cordScale") as? Double ?? Self.defaultScale)
        _charmZoom = State(initialValue:
            UserDefaults.standard.object(forKey: "charmZoom") as? Double ?? Self.defaultScale)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                section("Shortcuts") {
                    row("Dangle / Undangle") {
                        KeyboardShortcuts.Recorder("", name: .toggleDangle)
                    }
                    boxDivider
                    row("Perform its ritual") {
                        KeyboardShortcuts.Recorder("", name: .flickCharm)
                    }
                    boxDivider
                    row("Send to back / bring to front") {
                        KeyboardShortcuts.Recorder("", name: .toggleDepth)
                    }
                } footnote: {
                    caption("Each charm answers its ritual in its own way — a flick, a wish, a fresh garland. Sent to back, the charm hangs behind your windows, over the desktop. Works anywhere; no accessibility permission needed.")
                }

                section("Position") {
                    row("Dangle the charm") {
                        Picker("", selection: $position) {
                            ForEach(HangPosition.allCases, id: \.self) { p in
                                Text(p.rawValue).tag(p)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 230)
                    }
                    // Only with a second display attached; one screen has
                    // nothing to choose between.
                    if displays.count > 1 {
                        boxDivider
                        row("Hang from") {
                            Picker("", selection: Binding(
                                get: { displays.contains { $0.id == storedDisplay } ? storedDisplay : "" },
                                set: { onHangDisplay($0) }
                            )) {
                                ForEach(displays) { d in
                                    Text(d.name).tag(d.id)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 230)
                        }
                    }
                } footnote: {
                    caption(displays.count > 1
                        ? "Or place it by hand: drag the charm up to the top edge and slide it anywhere along your screen. If that display is unplugged, the charm comes home to the main display until it returns."
                        : "Or place it by hand: drag the charm up to the top edge and slide it anywhere along your screen.")
                }

                section("Tailoring") {
                    row("Cord length") {
                        Slider(value: $cordScale, in: 0.6...1.6)
                            .frame(width: 230)
                    }
                    boxDivider
                    row("Charm size") {
                        Slider(value: $charmZoom, in: 0.7...1.6)
                            .frame(width: 230)
                    }
                    boxDivider
                    HStack {
                        Spacer()
                        Button("Hang it as designed") {
                            cordScale = Self.defaultScale
                            charmZoom = Self.defaultScale
                        }
                        .disabled(cordScale == Self.defaultScale &&
                                  charmZoom == Self.defaultScale)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                } footnote: {
                    caption("Let the cord drop deeper or hang the charm bigger; the swing stays the same. The button returns both to the studio's cut.")
                }

                section("Rituals", sleeping: !isPackaged) {
                    row("Hang at login",
                        detail: "The charm is already there when you sit down to work.") {
                        Toggle("", isOn: $hangAtLogin)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    boxDivider
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bless a moment").font(.system(size: 14))
                        caption("One line in a script blesses a deploy, a push, a demo: the charm comes forward, drops in if it was away, and performs its ritual.")
                        HStack(spacing: 8) {
                            Text(verbatim: "open \"luckydangle://bless\"")
                                .font(.system(size: 13, design: .monospaced))
                            Spacer()
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString("open \"luckydangle://bless\"", forType: .string)
                            } label: {
                                Image(systemName: "doc.on.doc").font(.system(size: 13))
                            }
                            .buttonStyle(.plain)
                            .help("Copy")
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.06)))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                } footnote: {
                    EmptyView()
                }
            }
            .padding(2)
        }
        .onChange(of: position) { newValue in
            onPosition(newValue.fraction)
        }
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displays = HangDisplay.options
        }
        .onChange(of: cordScale) { _, new in
            onCordScale(new)
        }
        .onChange(of: charmZoom) { _, new in
            onCharmZoom(new)
        }
        .onChange(of: hangAtLogin) { enabled in
            guard isPackaged else { return }
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // e.g. the user denied it in System Settings; reflect reality
                hangAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
    }

    /// System Settings grammar: a small kerned header, then a rounded group
    /// box of rows, then an optional footnote.
    @ViewBuilder
    private func section(_ title: String, sleeping: Bool = false,
                         @ViewBuilder content: () -> some View,
                         @ViewBuilder footnote: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title.uppercased())
                    .font(.system(size: 11.5, weight: .semibold))
                    .kerning(0.8)
                    .foregroundStyle(.secondary)
                if sleeping {
                    Text("with the packaged app")
                        .font(.system(size: 11))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.primary.opacity(0.07)))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.leading, 4)

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
            .disabled(sleeping)
            .opacity(sleeping ? 0.5 : 1)

            footnote().padding(.leading, 4)
        }
    }

    /// One settings row: label (plus optional detail line) left, control right.
    private func row(_ label: String, detail: String? = nil,
                     @ViewBuilder control: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.system(size: 14))
                if let detail {
                    caption(detail)
                }
            }
            Spacer()
            control()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var boxDivider: some View {
        Divider().padding(.leading, 16)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - About

private struct AboutPane: View {
    /// The packaged app reads its real version; the bare debug binary has no
    /// Info.plist and says so honestly.
    private var versionText: String {
        if let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            return "Version \(v)"
        }
        return "Development build"
    }

    /// The optional ownership line. A stamped copy proudly names its person
    /// (or the company that gifted it); an unstamped copy gets a gentle,
    /// no-blame nudge. Names arrive only through the signed "Make it yours"
    /// link — there is deliberately nothing to type here.
    @ViewBuilder
    private var ownership: some View {
        if let owner = OwnershipStamp.owner {
            Text(owner.kind == .organization
                 ? "These charms, and all their luck, are brought to you by \(owner.name)."
                 : "These charms, and all the luck they bring, belong to \(owner.name).")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 360, alignment: .leading)
        } else {
#if LUCKYDANGLE_MAS
            // A Store buyer has already paid, and Apple forbids links to
            // outside purchases; the stamp line above still appears if a
            // "Make it yours" link ever arrives.
            EmptyView()
#else
            VStack(alignment: .leading, spacing: 3) {
                Text("All this luck belongs to no one yet.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("If Lucky Dangle is yours, the Make it yours link in " +
                     "your welcome email writes your name here. If it found " +
                     "you another way, capture the luck for good at")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 360, alignment: .leading)
                Link("luckydangle.app", destination: URL(string: "https://luckydangle.app/#pricing")!)
                    .font(.system(size: 12))
            }
#endif
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Lucky Dangle").font(.system(size: 18, weight: .semibold))
                Text("A lucky charm for your Mac.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("Hi, I'm Karthik. I made this for fun, because I love the " +
                     "small rituals that carry meaning in the offline world: a " +
                     "charm at the doorway, a fresh garland on a Saturday " +
                     "morning. Our work lives on screens now, and I wanted some " +
                     "of that to come along. So here's a tiny museum for the " +
                     "edge of yours. Flick a charm before the big demo. I hope " +
                     "you enjoy it, and I'm always open to ideas.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 360, alignment: .leading)
                    .padding(.top, 10)
                // Where to find the museum and its curator.
                HStack(spacing: 8) {
                    Link("luckydangle.app",
                         destination: URL(string: "https://luckydangle.app")!)
                    Text("·").foregroundStyle(.tertiary)
                    Link("karthikmahadevan.com",
                         destination: URL(string: "https://karthikmahadevan.com")!)
                }
                .font(.system(size: 12))
                .padding(.top, 10)
                Text(versionText)
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
                ownership
                    .padding(.top, 10)
                Spacer()
                Text("Every charm here is a real tradition, hung with respect.")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            // The easter egg: the curator himself, live physics and all —
            // grab him, flick him, he took the job knowing. The negative top
            // padding lifts the clipped hang area to the tab bar's divider,
            // so the cord springs from that line instead of bleeding up
            // behind the tabs (unclipped, the rope's off-frame leader drew
            // clear through the toolbar).
            VStack(spacing: 0) {
                MiniDangle(charm: .creator, zoom: 2.9, worldWidth: 130,
                           cordWidth: 0.7, calmEntrance: true)
                    .frame(width: 377, height: 470, alignment: .top)
                    .clipped()
            }
            .padding(.top, -24)
            .padding(.trailing, 8)
        }
    }
}

// MARK: - Mini dangle

/// Reference bag mapping charms to their gallery miniatures' rope models.
/// A class on purpose: filling it from makeNSView must not re-invalidate
/// the SwiftUI view tree.
private final class MiniRegistry {
    var models: [Charm: RopeModel] = [:]
}

/// A live, grabbable miniature charm on its own rope — the same physics as the
/// real thing, hung from the top of a gallery card.
private struct MiniDangle: NSViewRepresentable {
    let charm: Charm
    /// Visual magnification (see CharmView.zoom); physics stays in model
    /// points and the world is worldWidth wide pre-zoom.
    var zoom: CGFloat = 1
    var worldWidth: Double = 220
    /// Cord stroke in model points (see CharmView.cordWidth) — the About
    /// curator's 2.9× zoom thins it so the cord stays thread, not rope.
    var cordWidth: CGFloat = 2
    /// A calmer drop-in for the big zoomed curator: scaled-down entrance
    /// kick and a softer anchor ease, so the arrival doesn't slam the
    /// clipped frame edges.
    var calmEntrance = false
    /// Hands the freshly made rope model back to the card, so its ritual
    /// button can act on this exact miniature.
    var onModel: ((RopeModel) -> Void)? = nil

    func makeNSView(context: Context) -> CharmHostingView {
        // Shorter thread for single charms so the charm dominates the card;
        // the garland keeps more rope for its chilies to ride. Account for the
        // gallery's 1.15x zoom and the coal below the rope end: the former .8/.85
        // scales left these assemblies on the 200pt clipping edge.
        let threadScale: Double
        switch charm {
        case .nimbuMirchi: threadScale = 0.65
        case .nazar, .customEmoji: threadScale = 0.70
        case .photoPrint: threadScale = 0.54
        case .scarab: threadScale = 0.58
        default: threadScale = 0.6
        }
        let mini = RopeModel(anchorX: worldWidth / 2, viewWidth: worldWidth,
                             segmentScale: threadScale)
        mini.charm = charm
        mini.allowsUnhook = false
        if calmEntrance {
            mini.entranceKickScale = 0.35
            mini.dropEase = 0.05
        }
        mini.setDangled(true)
        let host = CharmHostingView(rootView: CharmView(model: mini, zoom: zoom,
                                                        cordWidth: cordWidth))
        // feed the cursor so miniatures get the fidget-brush too — they
        // never had push physics, only grab (Karthik felt the difference)
        let z = zoom
        mini.mouseProvider = { [weak host] in
            guard let host, let win = host.window else { return nil }
            let p = win.convertPoint(fromScreen: NSEvent.mouseLocation)
            var v = host.convert(p, from: nil)
            if !host.isFlipped { v.y = host.bounds.height - v.y }
            return CGPoint(x: v.x / z, y: v.y / z)
        }
        onModel?(mini)
        return host
    }

    func updateNSView(_ view: CharmHostingView, context: Context) {
        view.rootView.model.charm = charm
    }
}
