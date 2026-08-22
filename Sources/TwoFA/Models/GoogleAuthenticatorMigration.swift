import Foundation

/// Decodes Google Authenticator's account-export format. When you tap
/// "Transfer accounts → Export accounts" in Google Authenticator, it renders
/// one or more QR codes containing a URL like:
///
///   otpauth-migration://offline?data=<url-safe base64 protobuf>
///
/// That payload is a `MigrationPayload` protobuf holding every account's
/// secret, name, issuer, algorithm, and digit count — a completely different
/// format from the standard `otpauth://totp/...` URI this app parses for a
/// single account, which is why those codes previously couldn't be imported.
enum GoogleAuthenticatorMigration {
    struct ImportedEntry {
        let account: Account
        let secret: Data
    }

    struct Payload {
        let entries: [ImportedEntry]
        let batchIndex: Int
        let batchSize: Int
    }

    static func parse(_ raw: String) -> Payload? {
        guard let url = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "otpauth-migration",
              url.host?.lowercased() == "offline",
              let dataItem = url.queryItems?.first(where: { $0.name == "data" }),
              let encoded = dataItem.value,
              let protobufData = base64URLDecode(encoded)
        else {
            return nil
        }

        let payload = parsePayload(protobufData)
        guard !payload.entries.isEmpty else { return nil }
        return payload
    }

    // MARK: - Base64

    /// The `data` query parameter is URL-safe base64 without padding.
    private static func base64URLDecode(_ string: String) -> Data? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64.append("=") }
        return Data(base64Encoded: base64)
    }

    // MARK: - MigrationPayload

    private static func parsePayload(_ data: Data) -> Payload {
        var decoder = ProtobufDecoder(data)
        var entries: [ImportedEntry] = []
        var batchIndex = 0
        var batchSize = 1

        while let (field, wireType) = decoder.nextTag() {
            switch field {
            case 1:
                if wireType == 2, let sub = decoder.readLengthDelimited(),
                   let entry = parseOtpParameters(sub) {
                    entries.append(entry)
                } else {
                    decoder.skip(wireType: wireType)
                }
            case 3:
                if wireType == 0, let value = decoder.readVarint() {
                    batchSize = Int(value)
                } else {
                    decoder.skip(wireType: wireType)
                }
            case 4:
                if wireType == 0, let value = decoder.readVarint() {
                    batchIndex = Int(value)
                } else {
                    decoder.skip(wireType: wireType)
                }
            default:
                decoder.skip(wireType: wireType)
            }
        }

        return Payload(entries: entries, batchIndex: batchIndex, batchSize: max(batchSize, 1))
    }

    // MARK: - OtpParameters

    private static func parseOtpParameters(_ data: Data) -> ImportedEntry? {
        var decoder = ProtobufDecoder(data)
        var secret = Data()
        var name = ""
        var issuer = ""
        var algorithm: OTPAlgorithm = .sha1
        var digits = 6
        var type = 2

        while let (field, wireType) = decoder.nextTag() {
            switch field {
            case 1:
                if wireType == 2 { secret = decoder.readLengthDelimited() ?? Data() }
                else { decoder.skip(wireType: wireType) }
            case 2:
                if wireType == 2 { name = decoder.readLengthDelimited().flatMap { String(data: $0, encoding: .utf8) } ?? "" }
                else { decoder.skip(wireType: wireType) }
            case 3:
                if wireType == 2 { issuer = decoder.readLengthDelimited().flatMap { String(data: $0, encoding: .utf8) } ?? "" }
                else { decoder.skip(wireType: wireType) }
            case 4:
                if wireType == 0, let value = decoder.readVarint() {
                    switch value {
                    case 2: algorithm = .sha256
                    case 3: algorithm = .sha512
                    default: algorithm = .sha1
                    }
                } else {
                    decoder.skip(wireType: wireType)
                }
            case 5:
                if wireType == 0, let value = decoder.readVarint() {
                    digits = value == 2 ? 8 : 6
                } else {
                    decoder.skip(wireType: wireType)
                }
            case 6:
                if wireType == 0, let value = decoder.readVarint() {
                    type = Int(value)
                } else {
                    decoder.skip(wireType: wireType)
                }
            default:
                decoder.skip(wireType: wireType)
            }
        }

        guard type == 2 else { return nil }
        guard !secret.isEmpty else { return nil }

        let account = Account(
            label: name,
            issuer: issuer,
            algorithm: algorithm,
            digits: digits,
            period: 30
        )

        return ImportedEntry(account: account, secret: secret)
    }
}

/// Minimal protobuf wire-format reader, just enough for the fixed
/// `MigrationPayload` / `OtpParameters` schema above.
private struct ProtobufDecoder {
    private let bytes: [UInt8]
    private var index = 0

    init(_ data: Data) {
        bytes = [UInt8](data)
    }

    mutating func nextTag() -> (field: Int, wireType: Int)? {
        guard let tag = readVarint() else { return nil }
        return (Int(tag >> 3), Int(tag & 0x07))
    }

    mutating func readVarint() -> UInt64? {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while index < bytes.count {
            let byte = bytes[index]
            index += 1
            result |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return result }
            shift += 7
            guard shift < 64 else { return nil }
        }
        return nil
    }

    mutating func readLengthDelimited() -> Data? {
        guard let length = readVarint(),
              let count = Int(exactly: length),
              index + count <= bytes.count else {
            return nil
        }
        let slice = bytes[index..<(index + count)]
        index += count
        return Data(slice)
    }

    mutating func skip(wireType: Int) {
        switch wireType {
        case 0: _ = readVarint()
        case 1: index = min(index + 8, bytes.count)
        case 2: _ = readLengthDelimited()
        case 5: index = min(index + 4, bytes.count)
        default: break
        }
    }
}
