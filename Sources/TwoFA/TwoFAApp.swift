import SwiftUI

@main
struct TwoFAApp: App {
    @StateObject private var store = AccountStore()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView()
                .environmentObject(store)
        } label: {
            Text("2FA")
                .font(.system(size: 11, weight: .bold))
        }
        .menuBarExtraStyle(.window)

        Window("Add Account", id: "add-account") {
            AddAccountView()
                .environmentObject(store)
        }
        .windowResizability(.contentSize)

        Window("Preferences", id: "preferences") {
            PreferencesView()
                .environmentObject(store)
        }
        .windowResizability(.contentSize)

        Window("Import from Google Authenticator", id: "import") {
            ImportView()
                .environmentObject(store)
        }
        .windowResizability(.contentSize)
    }
}
