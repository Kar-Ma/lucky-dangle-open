import Foundation
import LicensingCore
import XCTest

final class LicenseTokenTests: XCTestCase {
    // Generated once from site/server/licensing.mjs with a disposable test key.
    // Production keys are never checked into the repository.
    private let publicKey = Data(base64Encoded: "A9P6BznJyObW2emyFmPkCb2gVqLbv/kGMLAeXbMolxg=")!
    private let token = "ldl1.eyJ2IjoxLCJraW5kIjoicGVyc29uYWwiLCJpZCI6ImxpY19maXh0dXJlIiwic3ViIjoiZW50X2ZpeHR1cmUiLCJuYW1lIjoiUHJpeWEiLCJpYXQiOjE4MDAwMDAwMDB9.nkBpFsDsHJOFtl9M4W-k4V7H1AJYBCe59KGKwWg6tBKgmFS7OydRhhINv032iKd4IBvIttvRgo1kjXrkYFCSDQ"

    func testVerifiesNodeIssuedFixtureOffline() throws {
        let verifier = try LicenseTokenVerifier(publicKeyRaw: publicKey)
        let payload = try verifier.verify(token)
        XCTAssertEqual(payload.version, 1)
        XCTAssertEqual(payload.kind, .personal)
        XCTAssertEqual(payload.licenseID, "lic_fixture")
        XCTAssertEqual(payload.entitlementID, "ent_fixture")
        XCTAssertEqual(payload.licensedTo, "Priya")
        XCTAssertEqual(payload.issuedAt, 1_800_000_000)
    }

    func testRejectsTamperedToken() throws {
        let verifier = try LicenseTokenVerifier(publicKeyRaw: publicKey)
        let tampered = token.replacingOccurrences(of: "UHJpeWE", with: "QWxpY2U")
        XCTAssertThrowsError(try verifier.verify(tampered)) { error in
            XCTAssertEqual(error as? LicenseTokenError, .invalidSignature)
        }
    }

    func testRejectsMalformedToken() throws {
        let verifier = try LicenseTokenVerifier(publicKeyRaw: publicKey)
        XCTAssertThrowsError(try verifier.verify("not-a-license")) { error in
            XCTAssertEqual(error as? LicenseTokenError, .invalidFormat)
        }
    }




    /// Verifies a real service-issued license against the production public
    /// key embedded in the app. Runs only when a token is supplied via
    /// LUCKYDANGLE_TEST_LICENSE (e.g. one issued by a preview deployment),
    /// so normal test runs skip it.
    func testVerifiesRealServiceLicenseWithEmbeddedKey() throws {
        guard let real = ProcessInfo.processInfo.environment["LUCKYDANGLE_TEST_LICENSE"],
              !real.isEmpty else {
            throw XCTSkip("Set LUCKYDANGLE_TEST_LICENSE to verify a real license")
        }
        let embedded = Data(base64Encoded: "rloClwlnJC+4MYCcGBeylfEIN+ZBR+ueOBExmITIfoY=")!
        let verifier = try LicenseTokenVerifier(publicKeyRaw: embedded)
        let payload = try verifier.verify(real)
        XCTAssertEqual(payload.version, 1)
        XCTAssertFalse(payload.licensedTo.isEmpty)
    }
}
