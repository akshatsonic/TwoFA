import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Window for importing accounts from a Google Authenticator export: scan
/// the export QR code(s) with the camera, or upload a screenshot of one.
struct ImportView: View {
    @EnvironmentObject private var store: AccountStore
    @Environment(\.dismiss) private var dismiss

    @State private var errorMessage: String?
    @State private var summary: String?
    @State private var importedTitles: [String] = []
    @State private var scannerID = UUID()

    var body: some View {
        VStack(spacing: 14) {
            Text("Import from Google Authenticator")
                .font(.title2.bold())
                .padding(.top, 16)

            CameraScannerView(
                onFound: { payload in handle(payload: payload) },
                onError: { message in errorMessage = message }
            )
            .id(scannerID)
            .frame(width: 380, height: 285)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3)))

            Text("Point your camera at the QR code from Google Authenticator → Transfer accounts → Export accounts.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)

            Button("Choose QR Image…") { chooseImage() }

            if !importedTitles.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(importedTitles, id: \.self) { title in
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text(title)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 130)
                .padding(.horizontal, 20)
            }

            if let summary {
                Text(summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 20)
            }

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 16)
        .frame(width: 460, height: 600)
    }

    private func handle(payload: String) {
        guard let parsed = GoogleAuthenticatorMigration.parse(payload) else {
            errorMessage = "That QR code isn't a Google Authenticator export."
            return
        }

        errorMessage = nil
        let imported = store.importAccounts(parsed.entries)
        importedTitles.append(contentsOf: imported.map(\.displayTitle))

        let count = imported.count
        if parsed.batchSize > 1 {
            summary = count > 0
                ? "Imported \(count) account\(count == 1 ? "" : "s") from QR \(parsed.batchIndex + 1) of \(parsed.batchSize)."
                : "No new accounts in QR \(parsed.batchIndex + 1) of \(parsed.batchSize) — they're already imported."
        } else {
            summary = count > 0
                ? "Imported \(count) account\(count == 1 ? "" : "s")."
                : "No new accounts — they're already imported."
        }

        scannerID = UUID()
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Choose a Google Authenticator Export QR Code"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        if let payload = QRImageDecoder.decode(imageURL: url) {
            handle(payload: payload)
        } else {
            errorMessage = "No QR code was found in that image."
        }
    }
}
