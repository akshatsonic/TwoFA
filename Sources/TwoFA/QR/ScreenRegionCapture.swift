import AppKit
import Foundation

/// Lets the user drag-select any region of the screen — the exact same
/// interaction as ⌘⇧4 — and hands back the path to what was captured so it
/// can be decoded for a QR code.
enum ScreenRegionCapture {
    enum CaptureError: Error {
        case cancelled
        case toolUnavailable
    }

    /// Runs the OS's built-in interactive screenshot tool. Because this uses
    /// the same secure, user-initiated capture path as the standard
    /// screenshot shortcuts, it does not require Screen Recording
    /// permission the way programmatic screen capture APIs do.
    static func captureRegion(completion: @escaping (Result<URL, CaptureError>) -> Void) {
        let screencapturePath = "/usr/sbin/screencapture"
        guard FileManager.default.isExecutableFile(atPath: screencapturePath) else {
            completion(.failure(.toolUnavailable))
            return
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("twofa-scan-\(UUID().uuidString).png")

        let process = Process()
        process.executableURL = URL(fileURLWithPath: screencapturePath)
        // -i: interactive drag-to-select, -x: suppress the shutter sound.
        process.arguments = ["-i", "-x", tempURL.path]

        process.terminationHandler = { _ in
            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: tempURL.path) {
                    completion(.success(tempURL))
                } else {
                    // Escape was pressed, or nothing was selected.
                    completion(.failure(.cancelled))
                }
            }
        }

        do {
            try process.run()
        } catch {
            completion(.failure(.toolUnavailable))
        }
    }
}
