import Foundation
import LicensingCore

/// The optional "Make it yours" ceremony. A signed token arrives through the
/// welcome email or the personalized download page (never typed, never
/// invented locally), the app verifies it offline against the embedded key,
/// and About learns whose luck the charms hold. Purely ceremonial: the charm
/// hangs identically with or without it.
enum OwnershipStamp {
    /// The public verification key, rotated Sept 1 2026; pair lives in the
    /// server's LICENSE_PRIVATE_KEY_PEM. Never sign with anything else.
    private static let publicKeyBase64 = "rloClwlnJC+4MYCcGBeylfEIN+ZBR+ueOBExmITIfoY="

    private static let tokenKey = "ownershipStampToken"

    struct Owner {
        let name: String
        let kind: LicenseKind
    }

    /// The stored, re-verified owner. Verification re-runs on every read so a
    /// hand-edited defaults entry simply reads as unstamped.
    static var owner: Owner? {
        guard let token = UserDefaults.standard.string(forKey: tokenKey) else { return nil }
        guard let payload = verify(token) else { return nil }
        return Owner(name: payload.licensedTo, kind: payload.kind)
    }

    /// Accepts a token from the luckydangle://yours link. Returns the owner
    /// when the signature holds; invalid tokens change nothing.
    @discardableResult
    static func adopt(token: String) -> Owner? {
        guard token.count < 4096, let payload = verify(token) else { return nil }
        UserDefaults.standard.set(token, forKey: tokenKey)
        return Owner(name: payload.licensedTo, kind: payload.kind)
    }

    private static func verify(_ token: String) -> LicensePayload? {
        guard let key = Data(base64Encoded: publicKeyBase64),
              let verifier = try? LicenseTokenVerifier(publicKeyRaw: key)
        else { return nil }
        return try? verifier.verify(token)
    }
}
