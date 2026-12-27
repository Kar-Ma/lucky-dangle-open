import AppKit

/// Ritual audio: local, tiny, and only ever heard when the user performs a
/// ritual themselves.
///
/// There was briefly a "Play ritual sounds" switch in Settings. It came out
/// (Karthik, Aug 17): the ring is two seconds and answers a deliberate act,
/// the system volume already governs it, and a settings window earns its
/// calm by refusing rows it does not need.
enum RitualSound {
    private static var active: NSSound?

    static func playGhanta() {
        guard let url = AppResources.bundle.url(forResource: "ghanta-ring",
                                                withExtension: "wav"),
              let sound = NSSound(contentsOf: url, byReference: false)
        else { return }
        active?.stop()
        sound.volume = 0.36
        active = sound
        sound.play()
    }
}
