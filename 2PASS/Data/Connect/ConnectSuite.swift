// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2026 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import CryptoKit
import Common

private struct Constants {
    static let sessionKeyByteCount = 32
}

/// The curve and hash a browser extension installation uses; the raw value is the suite byte of the pairing code.
public enum ConnectSuite: UInt8, CaseIterable, Sendable {
    case p256 = 1
    case p521 = 2
}

extension ConnectSuite {

    var compressedPublicKeyByteCount: Int {
        switch self {
        case .p256: 33
        case .p521: 67
        }
    }

    /// Raw `r‖s`, not DER.
    var signatureByteCount: Int {
        switch self {
        case .p256: 64
        case .p521: 132
        }
    }

    /// A push and a stored browser key carry no suite byte: the key's length tells the curve.
    init?(compressedPublicKeyByteCount byteCount: Int) {
        guard let suite = Self.allCases.first(where: { $0.compressedPublicKeyByteCount == byteCount }) else {
            return nil
        }
        self = suite
    }

    /// ECDSA over the message with the suite's hash (SHA-256 for P-256, SHA-512 for P-521).
    func isValidSignature(_ signature: Data, for message: Data, publicKey: Data) -> Bool {
        do {
            switch self {
            case .p256:
                let key = try P256.Signing.PublicKey(compressedRepresentation: publicKey)
                return key.isValidSignature(try P256.Signing.ECDSASignature(rawRepresentation: signature), for: message)
            case .p521:
                let key = try P521.Signing.PublicKey(compressedRepresentation: publicKey)
                return key.isValidSignature(try P521.Signing.ECDSASignature(rawRepresentation: signature), for: message)
            }
        } catch {
            return false
        }
    }

    /// Generates the phone's ephemeral key on the suite's curve and derives the session key from the whole ECDH secret.
    func makeSessionKeys(peerPublicKey: Data, salt: Data) throws -> ConnectInteractor.SessionKeys {
        let info = Data(Keys.Connect.session.utf8)

        switch self {
        case .p256:
            let privateKey = P256.KeyAgreement.PrivateKey(compactRepresentable: true)
            let peerKey = try P256.KeyAgreement.PublicKey(compressedRepresentation: peerPublicKey)
            let sessionKey = try privateKey.sharedSecretFromKeyAgreement(with: peerKey).hkdfDerivedSymmetricKey(
                using: SHA256.self,
                salt: salt,
                sharedInfo: info,
                outputByteCount: Constants.sessionKeyByteCount
            )
            return .init(sessionKey: sessionKey, publicKeyDER: privateKey.publicKey.derRepresentation, hkdfSalt: salt)
        case .p521:
            let privateKey = P521.KeyAgreement.PrivateKey()
            let peerKey = try P521.KeyAgreement.PublicKey(compressedRepresentation: peerPublicKey)
            let sessionKey = try privateKey.sharedSecretFromKeyAgreement(with: peerKey).hkdfDerivedSymmetricKey(
                using: SHA512.self,
                salt: salt,
                sharedInfo: info,
                outputByteCount: Constants.sessionKeyByteCount
            )
            return .init(sessionKey: sessionKey, publicKeyDER: privateKey.publicKey.derRepresentation, hkdfSalt: salt)
        }
    }
}
