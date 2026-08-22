import CryptoKit
import Foundation

/// RFC 6238 TOTP implementation. Everything runs locally — the app never
/// talks to a network. A code stays "in sync with the server" purely
/// because both sides derive it from the same shared secret and the same
/// wall-clock time step, which is the entire trick behind TOTP.
enum TOTPGenerator {
    static func code(
        secret: Data,
        algorithm: OTPAlgorithm,
        digits: Int,
        period: Int,
        date: Date = Date()
    ) -> String {
        guard !secret.isEmpty, digits > 0, period > 0 else {
            return String(repeating: "-", count: max(digits, 6))
        }

        let counter = UInt64(date.timeIntervalSince1970 / Double(period))
        let counterBytes = withUnsafeBytes(of: counter.bigEndian) { Data($0) }
        let key = SymmetricKey(data: secret)

        let hmacBytes: [UInt8]
        switch algorithm {
        case .sha1:
            hmacBytes = Array(HMAC<Insecure.SHA1>.authenticationCode(for: counterBytes, using: key))
        case .sha256:
            hmacBytes = Array(HMAC<SHA256>.authenticationCode(for: counterBytes, using: key))
        case .sha512:
            hmacBytes = Array(HMAC<SHA512>.authenticationCode(for: counterBytes, using: key))
        }

        let offset = Int(hmacBytes[hmacBytes.count - 1] & 0x0F)
        let truncatedSlice = hmacBytes[offset..<(offset + 4)]
        let truncatedValue = truncatedSlice.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        let binCode = truncatedValue & 0x7FFF_FFFF

        let mod = UInt32(pow(10.0, Double(digits)))
        let codeValue = binCode % mod

        return String(format: "%0\(digits)d", codeValue)
    }

    /// Seconds remaining before the current code expires.
    static func secondsRemaining(period: Int, date: Date = Date()) -> Int {
        guard period > 0 else { return 0 }
        let elapsed = Int(date.timeIntervalSince1970) % period
        return period - elapsed
    }

    static func fractionRemaining(period: Int, date: Date = Date()) -> Double {
        guard period > 0 else { return 0 }
        return Double(secondsRemaining(period: period, date: date)) / Double(period)
    }

    /// Splits "123456" into "123 456" for readability, halving as evenly as
    /// possible for odd digit counts.
    static func formatted(_ code: String) -> String {
        guard code.count > 4 else { return code }
        let mid = code.index(code.startIndex, offsetBy: code.count / 2)
        return "\(code[..<mid]) \(code[mid...])"
    }
}
