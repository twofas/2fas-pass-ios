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

/// A Connect-shaped code with non-hex fields must be refused, never crash the app.
@Suite("Connect session")
struct ConnectSessionTests {

    @Test func validCodeParsesAndVerifies() {
        let session = ConnectSession(qrCode: ConnectSessionFixture.qrCode())
        #expect(session?.verify() == true)
        #expect(session?.suite == .p256)
    }

    @Test func tamperedSignatureDoesNotVerify() {
        #expect(ConnectSession(qrCode: ConnectSessionFixture.qrCode(valid: false))?.verify() == false)
    }

    @Test func verifyWithNonHexFieldsIsFalse() {
        let code = Data("1:abc:zz:zz:zz".utf8).base64EncodedString()
        #expect(ConnectSession(qrCode: code)?.verify() == false)
    }

    // MARK: - Base45

    @Test(arguments: ConnectSuite.allCases)
    func base45CodeParsesAndVerifies(suite: ConnectSuite) throws {
        let payload = Base45ConnectFixture.payload(suite: suite)
        let session = try #require(ConnectSession(qrCode: payload.base45EncodedString()))

        #expect(session.version == .v2)
        #expect(session.suite == suite)
        #expect(session.sessionId == payload[2..<18].hexEncodedString())
        #expect(session.pkPersBeHex.count == suite.compressedPublicKeyByteCount * 2)
        #expect(session.pkEpheBeHex.count == suite.compressedPublicKeyByteCount * 2)
        #expect(session.signatureHex.count == suite.signatureByteCount * 2)
        #expect(session.pkPersBeHex == session.pkPersBeHex.lowercased())
        #expect(session.verify())
    }

    @Test func base45PayloadHasTheLengthOfItsSuite() {
        #expect(Base45ConnectFixture.payload(suite: .p256).count == 148)
        #expect(Base45ConnectFixture.payload(suite: .p521).count == 284)
        #expect(Base45ConnectFixture.payload(suite: .p256).base45EncodedString().count == 222)
        #expect(Base45ConnectFixture.payload(suite: .p521).base45EncodedString().count == 426)
    }

    @Test(arguments: ConnectSuite.allCases)
    func base45CodeWithTamperedSignatureDoesNotVerify(suite: ConnectSuite) {
        var payload = Base45ConnectFixture.payload(suite: suite)
        payload[payload.count - 1] ^= 0x01

        #expect(ConnectSession(qrCode: payload.base45EncodedString())?.verify() == false)
    }

    @Test(arguments: ConnectSuite.allCases)
    func base45CodeOfAnotherLengthIsRefused(suite: ConnectSuite) {
        let payload = Base45ConnectFixture.payload(suite: suite)

        #expect(ConnectSession(qrCode: (payload + [0x00]).base45EncodedString()) == nil)
        #expect(ConnectSession(qrCode: payload.dropLast().base45EncodedString()) == nil)
        #expect(ConnectSession(qrCode: payload.prefix(1).base45EncodedString()) == nil)
        #expect(ConnectSession(qrCode: "") == nil)
    }

    @Test func base45CodeWithUnknownSuiteOrSchemeIsRefused() {
        var unknownSuite = Base45ConnectFixture.payload(suite: .p256)
        unknownSuite[1] = 3
        var unknownScheme = Base45ConnectFixture.payload(suite: .p256)
        unknownScheme[0] = 9
        var mismatchedSuite = Base45ConnectFixture.payload(suite: .p256)
        mismatchedSuite[1] = ConnectSuite.p521.rawValue

        #expect(ConnectSession(qrCode: unknownSuite.base45EncodedString()) == nil)
        #expect(ConnectSession(qrCode: unknownScheme.base45EncodedString()) == nil)
        #expect(ConnectSession(qrCode: mismatchedSuite.base45EncodedString()) == nil)
    }

    @Test func surroundingWhitespaceIsNotIgnored() {
        let code = Base45ConnectFixture.payload(suite: .p256).base45EncodedString()

        #expect(ConnectSession(qrCode: code + " ") == nil)
    }
}

/// A browser extension's Base45 pairing code: `0x02 ‖ suite ‖ sessionId ‖ pkPersBe ‖ pkEpheBe ‖ signature`,
/// the signature over the lowercase hex of the three middle fields by the persistent key.
private enum Base45ConnectFixture {

    static func payload(suite: ConnectSuite) -> Data {
        let persistentKey = ConnectTestSigner(suite: suite)
        let ephemeralKey = ConnectTestSigner(suite: suite)
        let sessionId = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
        let message = sessionId.hexEncodedString() + persistentKey.publicKey.hexEncodedString() + ephemeralKey.publicKey.hexEncodedString()

        return Data([0x02, suite.rawValue])
            + sessionId
            + persistentKey.publicKey
            + ephemeralKey.publicKey
            + persistentKey.signature(for: Data(message.utf8))
    }
}

private extension Data {

    /// Base45 (RFC 9285) encoder, the mirror of `Data(base45Encoded:)`.
    func base45EncodedString() -> String {
        let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:")
        let bytes = [UInt8](self)
        var encoded = ""
        for index in stride(from: 0, to: bytes.count, by: 2) {
            if index + 1 < bytes.count {
                let value = Int(bytes[index]) << 8 | Int(bytes[index + 1])
                encoded.append(alphabet[value % 45])
                encoded.append(alphabet[value / 45 % 45])
                encoded.append(alphabet[value / 2025])
            } else {
                encoded.append(alphabet[Int(bytes[index]) % 45])
                encoded.append(alphabet[Int(bytes[index]) / 45])
            }
        }
        return encoded
    }
}

/// A browser extension's pairing code: `1:<sessionId>:<pkPersHex>:<pkEpheHex>:<signatureHex>`, base64-encoded,
/// the signature over `sessionId‖pkPersHex‖pkEpheHex` by the persistent key.
private enum ConnectSessionFixture {

    static func qrCode(valid: Bool = true) -> String {
        let persistentKey = P256.Signing.PrivateKey()
        let ephemeralKey = P256.Signing.PrivateKey()
        let sessionId = UUID().uuidString.lowercased()
        let pkPersHex = persistentKey.publicKey.compressedRepresentation.hexEncodedString()
        let pkEpheHex = ephemeralKey.publicKey.compressedRepresentation.hexEncodedString()
        let message = "\(sessionId)\(pkPersHex)\(pkEpheHex)".data(using: .utf8)!
        var signature = try! persistentKey.signature(for: message).rawRepresentation
        if valid == false {
            signature[0] ^= 0xFF
        }
        let payload = "1:\(sessionId):\(pkPersHex):\(pkEpheHex):\(signature.hexEncodedString())"
        return Data(payload.utf8).base64EncodedString()
    }
}
