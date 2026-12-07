// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2026 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import Foundation

private struct Constants {
    static let alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:"
    static let base = 45
    static let groupLength = 3
    static let invalidDigit = Int.max

    /// Digit of every ASCII code unit, `invalidDigit` outside the alphabet.
    static let digits: [Int] = {
        var digits = [Int](repeating: invalidDigit, count: 128)
        for (digit, character) in alphabet.utf8.enumerated() {
            digits[Int(character)] = digit
        }
        return digits
    }()
}

public extension Data {

    /// Decodes Base45 (RFC 9285). The text is taken as is: a space is a digit, so the caller must not trim it.
    init?(base45Encoded string: String) {
        let characters = string.utf8
        guard characters.count % Constants.groupLength != 1 else {
            return nil
        }

        var digits = [Int]()
        digits.reserveCapacity(characters.count)
        for character in characters {
            guard character < Constants.digits.count, Constants.digits[Int(character)] != Constants.invalidDigit else {
                return nil
            }
            digits.append(Constants.digits[Int(character)])
        }

        var decoded = Data(capacity: digits.count / Constants.groupLength * 2 + 1)
        var index = 0
        while index < digits.count {
            let pair = digits[index] + digits[index + 1] * Constants.base
            if index + 2 < digits.count {
                let triple = pair + digits[index + 2] * Constants.base * Constants.base
                guard triple <= Int(UInt16.max) else {
                    return nil
                }
                decoded.append(UInt8(triple >> 8))
                decoded.append(UInt8(triple & 0xFF))
            } else {
                guard pair <= Int(UInt8.max) else {
                    return nil
                }
                decoded.append(UInt8(pair))
            }
            index += Constants.groupLength
        }
        self = decoded
    }
}
