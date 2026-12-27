import Foundation

/// The SPM resource bundle, found where the PACKAGED app actually keeps it.
///
/// SPM's generated `Bundle.module` accessor for EXECUTABLE targets checks
/// only two places: the .app bundle ROOT (where codesign forbids stray
/// files, so make-app.sh can never put it there) and the absolute .build
/// path baked in at compile time. That second path exists only on the dev
/// Mac — which is why the packaged app ran fine here and died at launch on
/// the first outside install (a friend's MacBook Air, Aug 8: "Fatal error:
/// could not load resource bundle"). Library targets get a smarter
/// accessor that checks Contents/Resources; executables do not.
///
/// make-app.sh ships the bundle at Contents/Resources — look there first,
/// and keep `Bundle.module` as the fallback so the bare debug binary and
/// preview renders keep working from .build.
enum AppResources {
    static let bundle: Bundle = {
        if let url = Bundle.main.resourceURL?
            .appendingPathComponent("LuckyDangle_LuckyDangle.bundle"),
           let found = Bundle(url: url) {
            return found
        }
        return Bundle.module
    }()
}
