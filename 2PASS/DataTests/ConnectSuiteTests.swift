// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2026 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import Foundation
import Testing
import CryptoKit
import Common
@testable import Data

@Suite("Connect suite")
struct ConnectSuiteTests {

    private let message = Data("0123456789abcdef".utf8)
    private let salt = Data(repeating: 0x5A, count: 16)

    @Test func suiteFollowsTheCompressedKeyLength() {
        #expect(ConnectSuite(compressedPublicKeyByteCount: 33) == .p256)
        #expect(ConnectSuite(compressedPublicKeyByteCount: 67) == .p521)
        #expect(ConnectSuite(compressedPublicKeyByteCount: 65) == nil)
        #expect(ConnectSuite(compressedPublicKeyByteCount: 0) == nil)
    }

    @Test(arguments: ConnectSuite.allCases)
    func signatureOfTheSuiteVerifies(suite: ConnectSuite) {
        let signer = ConnectTestSigner(suite: suite)
        let signature = signer.signature(for: message)

        #expect(signer.publicKey.count == suite.compressedPublicKeyByteCount)
        #expect(signature.count == suite.signatureByteCount)
        #expect(suite.isValidSignature(signature, for: message, publicKey: signer.publicKey))
    }

    @Test(arguments: ConnectSuite.allCases)
    func tamperedSignatureDoesNotVerify(suite: ConnectSuite) {
        let signer = ConnectTestSigner(suite: suite)
        var signature = signer.signature(for: message)
        signature[signature.count - 1] ^= 0x01

        #expect(suite.isValidSignature(signature, for: message, publicKey: signer.publicKey) == false)
    }

    @Test(arguments: [(ConnectSuite.p256, ConnectSuite.p521), (.p521, .p256)])
    func otherSuitesKeyAndSignatureAreRefused(suite: ConnectSuite, other: ConnectSuite) {
        let signer = ConnectTestSigner(suite: other)

        #expect(suite.isValidSignature(signer.signature(for: message), for: message, publicKey: signer.publicKey) == false)
    }

    @Test func p256SessionKeyMatchesTheBrowsersDerivation() throws {
        let browserKey = P256.KeyAgreement.PrivateKey()
        let keys = try ConnectSuite.p256.makeSessionKeys(peerPublicKey: browserKey.publicKey.compressedRepresentation, salt: salt)

        let phoneKey = try P256.KeyAgreement.PublicKey(derRepresentation: keys.publicKeyDER)
        let expected = try browserKey.sharedSecretFromKeyAgreement(with: phoneKey).hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: salt,
            sharedInfo: Data("SessionKey".utf8),
            outputByteCount: 32
        )
        #expect(keys.sessionKey == expected)
        #expect(keys.hkdfSalt == salt)
    }

    @Test func p521SessionKeyMatchesTheBrowsersDerivation() throws {
        let browserKey = P521.KeyAgreement.PrivateKey()
        let keys = try ConnectSuite.p521.makeSessionKeys(peerPublicKey: browserKey.publicKey.compressedRepresentation, salt: salt)

        #expect(keys.publicKeyDER.count == 158)
        let phoneKey = try P521.KeyAgreement.PublicKey(derRepresentation: keys.publicKeyDER)
        let expected = try browserKey.sharedSecretFromKeyAgreement(with: phoneKey).hkdfDerivedSymmetricKey(
            using: SHA512.self,
            salt: salt,
            sharedInfo: Data("SessionKey".utf8),
            outputByteCount: 32
        )
        #expect(keys.sessionKey == expected)
    }

    @Test func sessionKeyRefusesAPeerKeyOfTheOtherCurve() {
        let browserKey = P256.KeyAgreement.PrivateKey()

        #expect(throws: (any Error).self) {
            try ConnectSuite.p521.makeSessionKeys(peerPublicKey: browserKey.publicKey.compressedRepresentation, salt: salt)
        }
    }
}

/// A browser extension's persistent key on the curve of a suite.
struct ConnectTestSigner {

    let publicKey: Data
    private let sign: (Data) -> Data

    init(suite: ConnectSuite) {
        switch suite {
        case .p256:
            let key = P256.Signing.PrivateKey()
            publicKey = key.publicKey.compressedRepresentation
            sign = { try! key.signature(for: $0).rawRepresentation }
        case .p521:
            let key = P521.Signing.PrivateKey()
            publicKey = key.publicKey.compressedRepresentation
            sign = { try! key.signature(for: $0).rawRepresentation }
        }
    }

    func signature(for message: Data) -> Data {
        sign(message)
    }
}
