import SwiftUI

/// Window for managing existing accounts: reorder, rename, or remove.
struct PreferencesView: View {
    @EnvironmentObject private var store: AccountStore
    @State private var accountToDelete: Account?
    @State private var editingAccount: Account?
    @State private var editingText: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accounts")
                .font(.title2.bold())
                .padding(.top, 16)
                .padding(.horizontal, 20)

            if store.accounts.isEmpty {
                Text("No accounts yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.sortedAccounts) { account in
                        HStack {
                            Button {
                                editingText = account.displayName ?? ""
                                editingAccount = account
                            } label: {
                                Image(systemName: "pencil")
                            }
                            .buttonStyle(.plain)
                            .help("Change label")

                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.displayTitle)
                                    .font(.system(size: 13, weight: .medium))
                                if let subtitle = account.displaySubtitle {
                                    Text(subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(account.algorithm.rawValue)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Button(role: .destructive) {
                                accountToDelete = account
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.plain)
                            .help("Remove account")
                        }
                        .padding(.vertical, 4)
                    }
                    .onMove { source, destination in
                        store.move(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.inset)
            }

            Text("Codes and secret keys are stored securely in the macOS Keychain on this Mac — never uploaded anywhere.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
        }
        .frame(width: 440, height: 440)
        .confirmationDialog(
            "Remove \(accountToDelete?.displayTitle ?? "this account")?",
            isPresented: Binding(
                get: { accountToDelete != nil },
                set: { if !$0 { accountToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                if let account = accountToDelete {
                    store.removeAccount(account)
                }
                accountToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                accountToDelete = nil
            }
        } message: {
            Text("You won't be able to generate codes for this account unless you add it again from its QR code or secret key.")
        }
        .sheet(item: $editingAccount) { editing in
            labelEditor(for: editing)
        }
    }

    /// Small sheet shown when the pencil button next to an account is
    /// clicked, letting the user change (or clear) its custom label.
    /// (Deliberately a `.sheet` rather than a `.popover` — a popover
    /// anchored to a button inside a `List` row gets torn down as soon as
    /// the List re-diffs, which made it flash open and immediately close.)
    private func labelEditor(for account: Account) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Label").font(.headline)

            TextField(account.defaultTitle, text: $editingText)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
                .onSubmit { saveLabel(for: account) }

            Text("Only visible to you here and in the menu bar. Leave blank to use \"\(account.defaultTitle)\".")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(width: 220, alignment: .leading)

            HStack {
                Spacer()
                Button("Cancel") {
                    editingAccount = nil
                }
                Button("Save") {
                    saveLabel(for: account)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
    }

    private func saveLabel(for account: Account) {
        store.setDisplayName(editingText, for: account)
        editingAccount = nil
    }
}
