// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2026 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import Foundation
import Testing
import Common

@Suite("Base45")
struct Base45Tests {

    @Test(arguments: [
        ("BB8", "AB"),
        ("%69 VD92EX0", "Hello!!"),
        ("UJCLQE7W581", "base-45"),
        ("QED8WEX0", "ietf!"),
        ("", "")
    ])
    func decodesRFC9285Vectors(encoded: String, text: String) {
        #expect(Data(base45Encoded: encoded) == Data(text.utf8))
    }

    @Test(arguments: [
        "bb8",  // outside the alphabet
        "BB=",  // outside the alphabet
        "A",    // length % 3 == 1
        "BB8A", // length % 3 == 1
        "GGW",  // triple 65536
        "::"    // pair 2024
    ])
    func refusesMalformedText(encoded: String) {
        #expect(Data(base45Encoded: encoded) == nil)
    }

    @Test func largestGroupsDecode() {
        #expect(Data(base45Encoded: "FGW") == Data([0xFF, 0xFF]))
        #expect(Data(base45Encoded: "U5") == Data([0xFF]))
    }
}
