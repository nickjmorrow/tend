import CryptoKit
import Foundation

/// Something that can sign a decision as one of his devices. The real one keeps its key in the Secure Enclave and
/// asks for Face ID or Touch ID; tests use a key in memory.
public protocol Signer: Sendable {
    /// The public key, as the PEM text that goes into the harness's `tend/keys.json`.
    var publicKeyPEM: String { get }
    /// The public key in DER form; the key's id is taken from these bytes.
    var publicKeyDER: Data { get }
    /// An ECDSA P-256 signature over the SHA-256 of `statement`, in DER form.
    func sign(_ statement: Data) async throws -> Data
}

public extension Signer {
    /// How the hub and GitHub name this key: the first 16 hex characters of the SHA-256 of its DER bytes.
    var keyID: String { KeyID.of(der: publicKeyDER) }
}

public enum KeyID {
    public static let length = 16

    public static func of(der: Data) -> String {
        String(SHA256.hash(data: der).map { String(format: "%02x", $0) }.joined().prefix(length))
    }
}

/// A key held in memory: for tests and previews only. It asks for nothing and is gone when the app quits.
public struct MemorySigner: Signer {
    private let key: P256.Signing.PrivateKey

    public init(key: P256.Signing.PrivateKey = P256.Signing.PrivateKey()) {
        self.key = key
    }

    public var publicKeyPEM: String { key.publicKey.pemRepresentation }
    public var publicKeyDER: Data { key.publicKey.derRepresentation }

    public func sign(_ statement: Data) async throws -> Data {
        try key.signature(for: statement).derRepresentation
    }
}

/// The exact bytes a device signs for one decision. The hub verifies these bytes and only then reads them, so the
/// only rule is that they are the JSON object the harness's `ops/tend/sign.py` expects.
public struct StatementBuilder: Sendable {
    public static let version = 1

    public let keyID: String
    public let now: @Sendable () -> Date

    public init(keyID: String, now: @escaping @Sendable () -> Date = { Date() }) {
        self.keyID = keyID
        self.now = now
    }

    public func statement(_ decision: Decision, for change: Change) throws -> Data {
        var fields: [String: Any] = [
            "v": Self.version,
            "decision": decision.word,
            "patch": change.changeHash,
            "item": change.item,
            "lane": change.lane.rawValue,
            "device": keyID,
            "at": ISO8601DateFormatter().string(from: now()),
        ]
        if let note = decision.note { fields["note"] = note }
        return try JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys, .withoutEscapingSlashes])
    }
}

public extension Decision {
    /// The word for this decision in a signed statement.
    var word: String {
        switch self {
        case .keep: "keep"
        case .drop: "drop"
        case .reword: "reword"
        }
    }
}
