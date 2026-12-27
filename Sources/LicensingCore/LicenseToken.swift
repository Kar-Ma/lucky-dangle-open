import CryptoKit
import Foundation

public enum LicenseKind: String, Codable, Sendable {
    case personal
    case organization
    case legacy
}

public struct LicensePayload: Codable, Equatable, Sendable {
    public let version: Int
    public let kind: LicenseKind
    public let licenseID: String
    public let entitlementID: String
    public let licensedTo: String
    public let issuedAt: Int

    enum CodingKeys: String, CodingKey {
        case version = "v"
        case kind
        case licenseID = "id"
        case entitlementID = "sub"
        case licensedTo = "name"
        case issuedAt = "iat"
    }
}

public enum LicenseTokenError: Error, Equatable {
    case invalidFormat
    case invalidEncoding
    case invalidSignature
    case invalidPayload
    case unsupportedVersion
}

/// Verifies the `ldl1.<payload>.<signature>` token emitted by the website's
/// server-only licensing module. It has no network behavior: once a token is
/// stored, Lucky Dangle can verify it and remain offline forever.
public struct LicenseTokenVerifier: Sendable {
    private let publicKey: Curve25519.Signing.PublicKey

    public init(publicKeyRaw: Data) throws {
        do {
            publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: publicKeyRaw)
        } catch {
            throw LicenseTokenError.invalidEncoding
        }
    }

    public func verify(_ token: String) throws -> LicensePayload {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "ldl1" else {
            throw LicenseTokenError.invalidFormat
        }
        guard let payloadData = Self.decodeBase64URL(String(parts[1])),
              let signature = Self.decodeBase64URL(String(parts[2])) else {
            throw LicenseTokenError.invalidEncoding
        }
        let signedPart = Data("ldl1.\(parts[1])".utf8)
        guard publicKey.isValidSignature(signature, for: signedPart) else {
            throw LicenseTokenError.invalidSignature
        }
        let payload: LicensePayload
        do {
            payload = try JSONDecoder().decode(LicensePayload.self, from: payloadData)
        } catch {
            throw LicenseTokenError.invalidPayload
        }
        guard payload.version == 1 else {
            throw LicenseTokenError.unsupportedVersion
        }
        guard !payload.licenseID.isEmpty,
              !payload.entitlementID.isEmpty,
              !payload.licensedTo.isEmpty else {
            throw LicenseTokenError.invalidPayload
        }
        return payload
    }

    private static func decodeBase64URL(_ value: String) -> Data? {
        guard !value.isEmpty,
              value.unicodeScalars.allSatisfy({
                  CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_"
              }) else { return nil }
        var base64 = value.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }
}
