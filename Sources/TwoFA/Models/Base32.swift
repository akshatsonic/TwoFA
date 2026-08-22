import Foundation

/// Minimal RFC 4648 Base32 decoder — enough to read the secrets embedded in
/// `otpauth://` QR codes and pasted-in setup keys.
enum Base32 {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
    private static let indexByChar: [Character: Int] = {
        var map = [Character: Int]()
        for (index, char) in alphabet.enumerated() {
            map[char] = index
        }
        return map
    }()

    static func decode(_ string: String) -> Data? {
        let cleaned = string
            .uppercased()
            .replacingOccurrences(of: "=", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")

        guard !cleaned.isEmpty else { return nil }

        var bitBuffer = 0
        var bitCount = 0
        var bytes = [UInt8]()

        for char in cleaned {
            guard let value = indexByChar[char] else {
                // Unknown character — not valid Base32, bail out.
                return nil
            }
            bitBuffer = (bitBuffer << 5) | value
            bitCount += 5
            if bitCount >= 8 {
                bitCount -= 8
                bytes.append(UInt8((bitBuffer >> bitCount) & 0xFF))
            }
        }

        return Data(bytes)
    }

    static func encode(_ data: Data) -> String {
        var bitBuffer = 0
        var bitCount = 0
        var output = ""

        for byte in data {
            bitBuffer = (bitBuffer << 8) | Int(byte)
            bitCount += 8
            while bitCount >= 5 {
                bitCount -= 5
                let index = (bitBuffer >> bitCount) & 0x1F
                output.append(alphabet[index])
            }
        }

        if bitCount > 0 {
            let index = (bitBuffer << (5 - bitCount)) & 0x1F
            output.append(alphabet[index])
        }

        return output
    }
}
