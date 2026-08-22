import Foundation

/// Parses the `otpauth://totp/...` URIs encoded in standard 2FA QR codes,
/// e.g. `otpauth://totp/GitHub:akshat?secret=JBSWY3DPEHPK3PXP&issuer=GitHub&digits=6&period=30`
enum OTPAuthURI {
    struct ParsedAccount {
        let account: Account
        let secret: Data
    }

    static func parse(_ raw: String) -> ParsedAccount? {
        guard let components = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "otpauth",
              components.host?.lowercased() == "totp"
        else {
            return nil
        }

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        var issuer = ""
        var label = path

        if let colonIndex = path.firstIndex(of: ":") {
            issuer = String(path[path.startIndex..<colonIndex]).trimmingCharacters(in: .whitespaces)
            label = String(path[path.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
        }

        var secretString = ""
        var algorithm: OTPAlgorithm = .sha1
        var digits = 6
        var period = 30

        for item in components.queryItems ?? [] {
            switch item.name.lowercased() {
            case "secret":
                secretString = item.value ?? ""
            case "issuer":
                if let value = item.value, !value.isEmpty {
                    issuer = value
                }
            case "algorithm":
                if let value = item.value, let parsed = OTPAlgorithm(rawValue: value.uppercased()) {
                    algorithm = parsed
                }
            case "digits":
                if let value = item.value, let parsed = Int(value) {
                    digits = parsed
                }
            case "period":
                if let value = item.value, let parsed = Int(value) {
                    period = parsed
                }
            default:
                break
            }
        }

        guard !secretString.isEmpty, let secretData = Base32.decode(secretString), !secretData.isEmpty else {
            return nil
        }

        if label.isEmpty { label = issuer }
        guard !label.isEmpty || !issuer.isEmpty else { return nil }

        let account = Account(
            label: label,
            issuer: issuer,
            algorithm: algorithm,
            digits: digits,
            period: period
        )

        return ParsedAccount(account: account, secret: secretData)
    }
}
