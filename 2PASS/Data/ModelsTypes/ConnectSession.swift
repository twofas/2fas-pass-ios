// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2025 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import CryptoKit
import Common

private struct Constants {
    static let headerByteCount = 2
    static let sessionIdByteCount = 16
    static let legacyElementCount = 5
}

public struct ConnectSession: Identifiable {
    public let version: ConnectSchemaVersion
    public let suite: ConnectSuite
    public let sessionId: String
    public let pkPersBeHex: String
    public let pkEpheBeHex: String
    public let signatureHex: String
    
    public var id: String {
        sessionId
    }
    
    public var data: Data? {
        "\(sessionId)\(pkPersBeHex)\(pkEpheBeHex)".data(using: .utf8)
    }
    
    public init(
        version: ConnectSchemaVersion,
        suite: ConnectSuite,
        sessionId: String,
        pkPersBeHex: String,
        pkEpheBeHex: String,
        signatureHex: String
    ) {
        self.version = version
        self.suite = suite
        self.sessionId = sessionId
        self.pkPersBeHex = pkPersBeHex
        self.pkEpheBeHex = pkEpheBeHex
        self.signatureHex = signatureHex
    }
    
    public func verify() -> Bool {
        guard let data else {
            return false
        }
        
        guard let key = Data(hexString: pkPersBeHex),
              let signature = Data(hexString: signatureHex) else {
            return false
        }

        guard suite.isValidSignature(signature, for: data, publicKey: key) else {
            Log("Connect session has wrong signature", module: .connect)
            return false
        }
        return true
    }
}

extension ConnectSession {

    /// Reads the scanned text as is. A lowercase letter or `=` means the legacy base64 code, anything else Base45.
    public init?(qrCode: String) {
        let isLegacy = qrCode.utf8.contains { $0 == UInt8(ascii: "=") || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains($0) }
        if isLegacy {
            self.init(legacyQRCode: qrCode)
        } else {
            self.init(base45QRCode: qrCode)
        }
    }

    /// `scheme ‖ suite ‖ sessionId ‖ pkPersBe ‖ pkEpheBe ‖ signature`; the length must match the suite exactly.
    private init?(base45QRCode qrCode: String) {
        guard let payload = Data(base45Encoded: qrCode),
              payload.count >= Constants.headerByteCount,
              let version = ConnectSchemaVersion(rawValue: Int(payload[0])),
              let suite = ConnectSuite(rawValue: payload[1]) else {
            return nil
        }

        let fieldByteCounts = [
            Constants.sessionIdByteCount,
            suite.compressedPublicKeyByteCount,
            suite.compressedPublicKeyByteCount,
            suite.signatureByteCount
        ]
        guard payload.count == Constants.headerByteCount + fieldByteCounts.reduce(0, +) else {
            return nil
        }

        var offset = Constants.headerByteCount
        let fields = fieldByteCounts.map { byteCount in
            defer { offset += byteCount }
            return payload[offset..<offset + byteCount].toHEXString()
        }

        self.init(
            version: version,
            suite: suite,
            sessionId: fields[0],
            pkPersBeHex: fields[1],
            pkEpheBeHex: fields[2],
            signatureHex: fields[3]
        )
    }

    /// Base64 of `scheme:sessionId:pkPersBeHex:pkEpheBeHex:signatureHex`, emitted only by P-256 installations.
    private init?(legacyQRCode qrCode: String) {
        guard let data = Data(base64Encoded: qrCode),
            let dataString = String(data: data, encoding: .utf8) else {
            return nil
        }
        
        let elements = dataString.split(separator: ":").map(String.init)

        guard elements.count == Constants.legacyElementCount,
              let versionInt = Int(elements[0]),
              let version = ConnectSchemaVersion(rawValue: versionInt) else {
            return nil
        }

        self.init(
            version: version,
            suite: .p256,
            sessionId: elements[1],
            pkPersBeHex: elements[2],
            pkEpheBeHex: elements[3],
            signatureHex: elements[4]
        )
    }
}
