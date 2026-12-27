import AppKit

/// Which display the charm hangs from (PROJECT.md roadmap 10). One stored
/// string — `hangDisplay`, the same key the Windows app uses — and one
/// resolver that runs again on every display change. Empty means "Main
/// display", which is what every install had before the choice existed, so
/// nobody's charm moves on update. A chosen display that is unplugged
/// resolves to the main display and resolves back by itself when it returns;
/// there is no extra state to keep in step.
enum HangDisplay {
    static let defaultsKey = "hangDisplay"

    struct Option: Identifiable, Equatable {
        /// "" for the main display, else the display's UUID.
        let id: String
        let name: String
    }

    /// The display System Settings calls main (menu bar, origin). Not
    /// `NSScreen.main`: that one follows the key window, so with Settings
    /// open on another display the charm's screen would quietly change.
    static var mainScreen: NSScreen? { NSScreen.screens.first }

    /// Stable across reconnects and reboots, where CGDirectDisplayID is not.
    /// Nil while a display is mid-removal — callers just skip that screen.
    static func uuid(of screen: NSScreen) -> String? {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
                as? NSNumber,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?
                .takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }

    /// The screen to span right now: the chosen one if it is attached,
    /// otherwise the main display.
    static func resolve() -> NSScreen? {
        let stored = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        if !stored.isEmpty,
           let chosen = NSScreen.screens.first(where: { uuid(of: $0) == stored }) {
            return chosen
        }
        return mainScreen
    }

    /// "Main display" plus every other attached display by its own name.
    /// Mirrored sets appear once, as AppKit reports them.
    static var options: [Option] {
        var list = [Option(id: "", name: "Main display")]
        for screen in NSScreen.screens.dropFirst() {
            guard let id = uuid(of: screen) else { continue }
            list.append(Option(id: id, name: screen.localizedName))
        }
        return list
    }

    /// The option the charm is hanging from right now — "" when the stored
    /// display is away (or has become the main display).
    static var selectedID: String {
        let stored = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        return options.contains { $0.id == stored } ? stored : ""
    }
}
