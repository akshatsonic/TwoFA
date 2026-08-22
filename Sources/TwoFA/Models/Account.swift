import Foundation

enum OTPAlgorithm: String, Codable, CaseIterable, Identifiable {
    case sha1 = "SHA1"
    case sha256 = "SHA256"
    case sha512 = "SHA512"

    var id: String { rawValue }
}

/// Non-secret metadata for a single 2FA account.
/// The shared secret itself is never stored here — it lives in the Keychain,
/// keyed by `id`.
struct Account: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var label: String
    var issuer: String
    var algorithm: OTPAlgorithm
    var digits: Int
    var period: Int
    var order: Int

    /// An optional custom nickname the user assigns. Purely cosmetic — it's
    /// only ever shown in this app's own UI, never used for the OTP
    /// computation or stored anywhere else. Falls back to the issuer/label
    /// that came from the QR code (or manual entry) whenever it's empty.
    var displayName: String?

    init(
        id: UUID = UUID(),
        label: String,
        issuer: String,
        algorithm: OTPAlgorithm = .sha1,
        digits: Int = 6,
        period: Int = 30,
        order: Int = 0,
        displayName: String? = nil
    ) {
        self.id = id
        self.label = label
        self.issuer = issuer
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.order = order
        self.displayName = displayName
    }

    /// The name/issuer this account would show if no custom label were set.
    var defaultTitle: String {
        issuer.isEmpty ? label : issuer
    }

    var displayTitle: String {
        let trimmed = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? defaultTitle : trimmed
    }

    var displaySubtitle: String? {
        let hasCustomLabel = !(displayName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

        if hasCustomLabel {
            // The custom label is shown as the title, so surface the
            // original issuer/account underneath for context.
            if !issuer.isEmpty, !label.isEmpty, label != issuer {
                return "\(issuer) · \(label)"
            }
            return defaultTitle.isEmpty ? nil : defaultTitle
        }

        guard !issuer.isEmpty, label != issuer, !label.isEmpty else { return nil }
        return label
    }
}
