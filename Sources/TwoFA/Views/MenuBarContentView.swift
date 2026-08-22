import SwiftUI
import AppKit

/// The dropdown panel shown when clicking the "2FA" item in the Mac menu
/// bar — mirrors a standard authenticator app: a scrolling list of accounts
/// with live-rotating codes, click any row to copy, plus Add/Preferences/Quit.
struct MenuBarContentView: View {
    @EnvironmentObject private var store: AccountStore
    @Environment(\.openWindow) private var openWindow

    @State private var now = Date()
    @State private var copiedID: UUID?
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("One-Time Passcodes")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)

            Divider()

            if store.accounts.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No accounts yet")
                        .fontWeight(.medium)
                    Text("Add one from a QR code to get started.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(store.sortedAccounts) { account in
                            CodeRow(
                                account: account,
                                now: now,
                                isCopied: copiedID == account.id,
                                onCopy: { copy(account) }
                            )
                        }
                    }
                }
                .frame(maxHeight: 340)
            }

            Divider()

            MenuBarActionRow(icon: "plus.circle", title: "Add Account…") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "add-account")
            }
            MenuBarActionRow(icon: "arrow.down.circle", title: "Import from Google Authenticator…") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "import")
            }
            MenuBarActionRow(icon: "gearshape", title: "Preferences…") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "preferences")
            }
            MenuBarActionRow(icon: "power", title: "Quit 2FA") {
                NSApp.terminate(nil)
            }
            .padding(.bottom, 4)
        }
        .frame(width: 320)
        .onReceive(timer) { tick in
            now = tick
        }
    }

    private func copy(_ account: Account) {
        let code = store.code(for: account).replacingOccurrences(of: " ", with: "")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(code, forType: .string)

        copiedID = account.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            if copiedID == account.id {
                copiedID = nil
            }
        }
    }
}
