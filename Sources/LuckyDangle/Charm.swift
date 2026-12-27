import Foundation

enum Charm: String, CaseIterable {
    /// The public collection: everything except the curator, who only
    /// hangs in About (CaseIterable's synthesized list would leak him
    /// into the gallery grid and the Choose-a-charm menu).
    static var allCases: [Charm] {
        [.nazar, .hamsa, .nimbuMirchi, .ghanta, .drishti, .chineseKnot,
         .daruma, .manekiNeko, .horseshoe, .scarab, .himmeli, .snowGlobe, .mistletoe, .photoPrint, .locket, .customEmoji]
    }

    /// App gallery arrivals, newest group first. Prepend future groups and retain
    /// earlier arrivals so their order and per-charm discovery survive updates.
    static let newGalleryCharms: [Charm] = [.snowGlobe, .mistletoe]
    static var galleryCases: [Charm] { newGalleryCharms + allCases.filter { !newGalleryCharms.contains($0) } }

    case nazar
    case hamsa
    // rawValue kept from the original drawn garland so saved selections
    // keep working; the artwork is now the generated sprite set (the drawn
    // version lost the Aug 7 side-by-side and retired to git history +
    // Artwork/nimbu-mirchi/retired-drawn/)
    case nimbuMirchi = "nimbuMirchiClassic"
    case ghanta
    case drishti
    case chineseKnot
    case daruma
    case manekiNeko
    case horseshoe
    case scarab
    case himmeli
    case mistletoe
    case snowGlobe = "snow-globe"
    case photoPrint = "photo-print"
    case locket
    var isPhotoCharm: Bool { self == .photoPrint || self == .locket }
    // the killer feature: hang whatever you want. One custom slot; the
    // chosen glyph lives in UserDefaults (customGlyphKey), not the rawValue,
    // so the case stays a plain enum and persistence stays trivial.
    case customEmoji
    // the easter egg: the curator himself, hanging only in the About pane —
    // excluded from allCases so he never appears in the gallery or menus
    case creator

    /// Emoji for the menu bar and Charm submenu — nil for drawn charms,
    /// which render their own artwork into the menu instead (AppDelegate).
    var menuBarGlyph: String? {
        switch self {
        case .nazar: return nil
        case .hamsa: return nil
        case .nimbuMirchi: return "🌶️"
        case .ghanta: return nil
        case .drishti: return nil
        case .chineseKnot: return nil
        case .daruma: return nil
        case .manekiNeko: return nil
        case .horseshoe: return nil
        case .scarab: return nil
        case .mistletoe: return nil
        case .snowGlobe: return nil
        case .himmeli: return nil
        case .photoPrint: return nil
        case .locket: return nil
        case .customEmoji: return Charm.customGlyph
        case .creator: return nil
        }
    }

    /// The user's chosen emoji for the custom dangle. 🍀 until they pick —
    /// the luckiest emoji that exists.
    static let customGlyphKey = "customEmojiGlyph"
    static var customGlyph: String {
        get { UserDefaults.standard.string(forKey: customGlyphKey) ?? "🍀" }
        set { UserDefaults.standard.set(newValue, forKey: customGlyphKey) }
    }

    /// First emoji-presentation grapheme in a string, for picker input:
    /// accepts real emoji (including VS16 sequences), rejects plain letters
    /// and digits (digits report isEmoji for keycap purposes).
    static func firstEmoji(in s: String) -> String? {
        for ch in s {
            let scalars = ch.unicodeScalars
            let isEmoji = scalars.contains { $0.properties.isEmojiPresentation }
                || scalars.contains { $0.value == 0xFE0F }
                || scalars.contains { $0.properties.isEmoji && $0.value >= 0x1F000 }
            if isEmoji { return String(ch) }
        }
        return nil
    }

    /// Distance (px) from the rope end down to the charm's visual center
    /// when hung from its top attach point (0 = the charm rides the rope
    /// end itself). Mirrors CharmView's attach fractions; RopeModel lifts
    /// the anchor by this much so charms hang at the same height they did
    /// when they were centered on the rope end.
    var hangOffset: Double {
        switch self {
        case .nazar: return 22.4           // 64pt frame, attach 15% from top
        case .hamsa: return 32.0           // 84pt canvas, bail measured 12% from top
        case .ghanta: return 35.9          // 84pt canvas, hitch-loop top at 7.3%
        case .drishti: return 31.1         // 84pt canvas, attach 13% from top
        case .chineseKnot: return 38.2     // 84pt canvas, bound join at silk apex, 4.5%
        case .daruma: return 23.0          // 64pt square master, attach 14% from top
        case .manekiNeko: return 31.1      // 84pt canvas, head top measured at y 0.112
        case .horseshoe: return 31.9       // 84pt canvas, cord loop atop the yoke ring (y 0.12)
        case .scarab: return 33.8          // 107pt frame, hitch-loop top at y 0.184
        case .photoPrint, .locket: return 49
        case .mistletoe: return 31
        case .snowGlobe: return 36.5
        case .himmeli: return 37.8         // 84pt canvas, top straw apex at y 0.05
        case .customEmoji: return 22.4     // 64pt frame, attach 15% from top
        case .creator: return 34.4         // 84pt canvas, bail hole measured at y 0.09
        case .nimbuMirchi: return 0        // the lemon threads onto the rope end
        }
    }

    // MARK: - Lore (shown on the Collection pane's plaque)

    /// Display name without the emoji, museum-plaque style.
    var plaqueName: String {
        switch self {
        case .nazar: return "Nazar boncuğu"
        case .hamsa: return "Hamsa"
        case .nimbuMirchi: return "Nimbu-mirchi"
        case .ghanta: return "Ghanta"
        case .drishti: return "Drishti bommai"
        case .chineseKnot: return "Páncháng jié"
        case .daruma: return "Daruma"
        case .manekiNeko: return "Maneki-neko"
        case .horseshoe: return "Horseshoe"
        case .scarab: return "Scarab"
        case .mistletoe: return "Mistletoe"
        case .snowGlobe: return "Snow Globe"
        case .himmeli: return "Himmeli"
        case .photoPrint: return "Photo print"
        case .locket: return "Photo locket"
        case .customEmoji: return "Emoji"
        case .creator: return "The Curator"
        }
    }

    var origin: String {
        switch self {
        case .nazar: return "Turkey and the Mediterranean"
        case .hamsa: return "Middle East and North Africa"
        case .nimbuMirchi: return "India"
        case .ghanta: return "India"
        case .drishti: return "South India"
        case .chineseKnot: return "China"
        case .daruma: return "Japan"
        case .manekiNeko: return "Japan"
        case .horseshoe: return "Europe and the Americas"
        case .scarab: return "Ancient Egypt"
        case .mistletoe: return "Winter keepsakes"
        case .snowGlobe: return "Winter keepsakes"
        case .himmeli: return "Finland"
        case .photoPrint, .locket: return "Yours"
        case .customEmoji: return "Yours"
        case .creator: return "Right here"
        }
    }

    /// One short line, museum-plaque style — hard cap of ~12 words, even for
    /// future charms. The curious can research; the plaque only invites.
    var lore: String {
        switch self {
        case .nazar: return
            "A glass eye that absorbs the envious gaze before it lands."
        case .hamsa: return
            "An open palm pouring blessings over the threshold it guards."
        case .nimbuMirchi: return
            "Seven chilies and a lemon that send misfortune on her way."
        case .ghanta: return
            "Rung to clear the air and mark a beginning."
        case .drishti: return
            "A guardian fierce enough to swallow the first glance whole."
        case .chineseKnot: return
            "One unbroken red cord carrying good fortune without end."
        case .daruma: return
            "One eye painted to make the wish, one when it arrives."
        case .manekiNeko: return
            "A raised paw that beckons good fortune in from the street."
        case .horseshoe: return
            "Nailed points-up over the door so the luck cannot spill."
        case .scarab: return
            "The beetle that rolls the sun into every new morning."
        case .photoPrint: return "A little moment, clipped where you can see it."
        case .locket: return "Someone you carry close, even here."
        case .mistletoe: return "A sprig for someone you have in mind."
        case .snowGlobe: return "A little storm to shake up, a quiet moment as it settles."
        case .himmeli: return
            "Hung for abundance, prosperity, and fruitful work."
        case .customEmoji: return
            "Whatever you hang with hope is a lucky charm."
        case .creator: return
            "He hung everything else; it was only fair."
        }
    }

    /// The ritual's name, shared by the menu item and the gallery cards.
    /// The daruma narrates its wish cycle, so its title reads live state.
    var ritualTitle: String {
        switch self {
        case .daruma:
            switch UserDefaults.standard.integer(forKey: "darumaEyes") {
            case 0: return "Make a wish — paint the first eye"
            case 1: return "Wish granted — paint the second eye"
            default: return "Begin anew — blank the eyes"
            }
        case .nimbuMirchi: return "Hang a fresh garland"
        case .ghanta: return "Ring the bell"
        case .drishti: return "Repaint the guardian"
        case .chineseKnot: return "Tie in good fortune"
        case .manekiNeko: return "Beckon good fortune"
        case .scarab: return "Spread the wings"
        case .mistletoe: return "Blow a kiss"
        case .snowGlobe: return "Summon a blizzard"
        case .himmeli: return "Set it turning"
        case .photoPrint: return "Hang the next photo"
        case .locket: return "Open the locket"
        default: return "Give it a flick"
        }
    }

    /// Gallery cards want a title that fits a small capsule; the daruma's
    /// narrated titles shorten to their verb half.
    var shortRitualTitle: String {
        switch self {
        case .daruma:
            switch UserDefaults.standard.integer(forKey: "darumaEyes") {
            case 0: return "Make a wish"
            case 1: return "Wish granted"
            default: return "Begin anew"
            }
        default: return ritualTitle
        }
    }
}
