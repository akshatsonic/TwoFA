import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Window for adding a new 2FA account: scan a QR code live with the
/// camera, upload an image containing one, or type in the secret by hand.
struct AddAccountView: View {
    @EnvironmentObject private var store: AccountStore
    @Environment(\.dismiss) private var dismiss

    private enum Mode: String, CaseIterable, Identifiable {
        case scan = "Scan"
        case upload = "Upload"
        case screen = "Screen"
        case manual = "Manual"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .scan
    @State private var errorMessage: String?
    @State private var isCapturingScreen = false

    // Set once a QR code has been successfully decoded, while the user
    // confirms/labels it before it's actually saved.
    @State private var pendingParsed: OTPAuthURI.ParsedAccount?
    @State private var pendingLabel = ""

    // Manual entry fields
    @State private var manualIssuer = ""
    @State private var manualLabel = ""
    @State private var manualSecret = ""
    @State private var manualDisplayName = ""
    @State private var manualAlgorithm: OTPAlgorithm = .sha1
    @State private var manualDigits = 6
    @State private var manualPeriod = 30

    var body: some View {
        VStack(spacing: 16) {
            if let pendingParsed {
                confirmView(for: pendingParsed)
            } else {
                Text("Add Account")
                    .font(.title2.bold())
                    .padding(.top, 16)

                Picker("", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.horizontal, 20)

                Group {
                    switch mode {
                    case .scan:
                        scanView
                    case .upload:
                        uploadView
                    case .screen:
                        screenSelectView
                    case .manual:
                        manualView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 20)
            }
        }
        .padding(.bottom, 16)
        .frame(width: 460, height: 520)
    }

    /// Shown after a QR code has been decoded (from any of Scan/Upload/
    /// Screen), so the user can give the account a custom label — purely
    /// for their own display purposes — before it's saved.
    private func confirmView(for parsed: OTPAuthURI.ParsedAccount) -> some View {
        VStack(spacing: 16) {
            Text("Account Found")
                .font(.title2.bold())
                .padding(.top, 16)

            VStack(alignment: .leading, spacing: 4) {
                Text(parsed.account.defaultTitle)
                    .font(.headline)
                if !parsed.account.issuer.isEmpty,
                   !parsed.account.label.isEmpty,
                   parsed.account.label != parsed.account.issuer {
                    Text(parsed.account.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 6) {
                Text("Label")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(parsed.account.defaultTitle, text: $pendingLabel)
                    .textFieldStyle(.roundedBorder)
                Text("Only visible to you here and in the menu bar. Leave blank to use the name above.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)

            Spacer()

            HStack {
                Button("Cancel") {
                    pendingParsed = nil
                    pendingLabel = ""
                }
                Spacer()
                Button("Add Account") {
                    confirmAdd(parsed)
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scanView: some View {
        VStack(spacing: 10) {
            CameraScannerView(
                onFound: { payload in handle(payload: payload) },
                onError: { message in errorMessage = message }
            )
            .frame(width: 380, height: 285)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3)))

            Text("Point your camera at a 2FA QR code")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
    }

    private var uploadView: some View {
        VStack(spacing: 14) {
            Image(systemName: "qrcode.viewfinder")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Button("Choose QR Image…") {
                chooseImage()
            }
            .controlSize(.large)

            Text("PNG, JPG, or a screenshot containing a QR code")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var screenSelectView: some View {
        VStack(spacing: 14) {
            Image(systemName: "viewfinder.rectangular")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Button("Select Area on Screen…") {
                startScreenSelection()
            }
            .controlSize(.large)
            .disabled(isCapturingScreen)

            Text(
                isCapturingScreen
                    ? "Drag to select the area with the QR code — press Esc to cancel."
                    : "Drag a box around any QR code visible on your screen — in a browser, another app, a photo, anywhere."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
        }
    }

    private var manualView: some View {
        Form {
            TextField("Issuer (e.g. GitHub)", text: $manualIssuer)
            TextField("Account label (e.g. name@email.com)", text: $manualLabel)
            TextField("Secret key (Base32)", text: $manualSecret)
                .textFieldStyle(.roundedBorder)
            TextField("Custom label (optional, only visible to you)", text: $manualDisplayName)
            Picker("Algorithm", selection: $manualAlgorithm) {
                ForEach(OTPAlgorithm.allCases) { Text($0.rawValue).tag($0) }
            }
            Stepper("Digits: \(manualDigits)", value: $manualDigits, in: 6...8)
            Stepper("Period: \(manualPeriod)s", value: $manualPeriod, in: 15...60, step: 15)

            Button("Add Account") {
                addManual()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(manualSecret.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 20)
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Choose a QR Code Image"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        if let payload = QRImageDecoder.decode(imageURL: url) {
            handle(payload: payload)
        } else {
            errorMessage = "No QR code was found in that image."
        }
    }

    private func startScreenSelection() {
        errorMessage = nil
        isCapturingScreen = true

        // Get this window out of the way before the screen freezes for
        // selection, then bring it back once the user is done.
        let window = NSApp.keyWindow
        window?.orderOut(nil)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            ScreenRegionCapture.captureRegion { result in
                isCapturingScreen = false
                window?.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)

                switch result {
                case .success(let url):
                    if let payload = QRImageDecoder.decode(imageURL: url) {
                        handle(payload: payload)
                    } else {
                        errorMessage = "No QR code was found in that selection."
                    }
                    try? FileManager.default.removeItem(at: url)
                case .failure(.cancelled):
                    break
                case .failure(.toolUnavailable):
                    errorMessage = "Couldn't open the screen selection tool. Try Upload Image instead."
                }
            }
        }
    }

    private func handle(payload: String) {
        guard let parsed = OTPAuthURI.parse(payload) else {
            errorMessage = "That QR code doesn't look like a 2FA setup code."
            return
        }
        errorMessage = nil
        pendingLabel = ""
        pendingParsed = parsed
    }

    private func confirmAdd(_ parsed: OTPAuthURI.ParsedAccount) {
        var account = parsed.account
        let trimmed = pendingLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        account.displayName = trimmed.isEmpty ? nil : trimmed

        if store.addAccount(account, secret: parsed.secret) {
            pendingParsed = nil
            dismiss()
        } else {
            errorMessage = "Couldn't save that account. Please try again."
        }
    }

    private func addManual() {
        guard let secretData = Base32.decode(manualSecret), !secretData.isEmpty else {
            errorMessage = "That secret key doesn't look like valid Base32."
            return
        }

        let label = manualLabel.isEmpty ? manualIssuer : manualLabel
        guard !label.isEmpty else {
            errorMessage = "Give the account a label or issuer name."
            return
        }

        let trimmedDisplayName = manualDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let account = Account(
            label: label,
            issuer: manualIssuer,
            algorithm: manualAlgorithm,
            digits: manualDigits,
            period: manualPeriod,
            displayName: trimmedDisplayName.isEmpty ? nil : trimmedDisplayName
        )

        if store.addAccount(account, secret: secretData) {
            dismiss()
        } else {
            errorMessage = "Couldn't save that account. Please try again."
        }
    }
}
