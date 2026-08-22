import Foundation
import Combine

/// Owns the in-memory list of accounts, persists non-secret metadata to a
/// JSON file in Application Support, and delegates secret storage to the
/// Keychain. This is the single source of truth the UI observes.
@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var accounts: [Account] = []

    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = base.appendingPathComponent("TwoFA", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("accounts.json")
        load()
    }

    var sortedAccounts: [Account] {
        accounts.sorted { $0.order < $1.order }
    }

    func code(for account: Account) -> String {
        guard let secret = KeychainStore.load(id: account.id) else {
            return String(repeating: "-", count: account.digits)
        }
        return TOTPGenerator.code(
            secret: secret,
            algorithm: account.algorithm,
            digits: account.digits,
            period: account.period
        )
    }

    @discardableResult
    func addAccount(_ account: Account, secret: Data) -> Bool {
        guard !secret.isEmpty else { return false }

        var newAccount = account
        newAccount.order = (accounts.map(\.order).max() ?? -1) + 1

        KeychainStore.save(id: newAccount.id, secret: secret)
        accounts.append(newAccount)
        persist()
        return true
    }

    /// Bulk-imports accounts (e.g. from a Google Authenticator export),
    /// skipping any whose secret is already stored so re-importing the same
    /// export is safe. Returns the accounts that were actually added.
    @discardableResult
    func importAccounts(_ entries: [GoogleAuthenticatorMigration.ImportedEntry]) -> [Account] {
        var knownSecrets = Set<Data>()
        for account in accounts {
            if let secret = KeychainStore.load(id: account.id) {
                knownSecrets.insert(secret)
            }
        }

        var imported: [Account] = []
        for entry in entries {
            guard !entry.secret.isEmpty, !knownSecrets.contains(entry.secret) else { continue }
            knownSecrets.insert(entry.secret)

            var account = entry.account
            account.order = (accounts.map(\.order).max() ?? -1) + 1
            KeychainStore.save(id: account.id, secret: entry.secret)
            accounts.append(account)
            imported.append(account)
        }

        if !imported.isEmpty {
            persist()
        }
        return imported
    }

    func removeAccount(_ account: Account) {
        KeychainStore.delete(id: account.id)
        accounts.removeAll { $0.id == account.id }
        persist()
    }

    /// Sets (or clears) an account's custom display label. Passing `nil` or
    /// an empty/whitespace-only string reverts it to the default
    /// issuer/account name.
    func setDisplayName(_ displayName: String?, for account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        let trimmed = displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        accounts[index].displayName = (trimmed?.isEmpty ?? true) ? nil : trimmed
        persist()
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        var ordered = sortedAccounts
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, account) in ordered.enumerated() {
            if let i = accounts.firstIndex(where: { $0.id == account.id }) {
                accounts[i].order = index
            }
        }
        persist()
    }

    // MARK: - Persistence (metadata only — never secrets)

    private func persist() {
        do {
            let data = try JSONEncoder().encode(accounts)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("TwoFA: failed to persist accounts: \(error)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? JSONDecoder().decode([Account].self, from: data) {
            accounts = decoded
        }
    }
}
