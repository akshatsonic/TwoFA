import AVFoundation
import AppKit
import SwiftUI

/// Live camera view that watches for a QR code and calls back with its
/// decoded string payload the moment one is found.
struct CameraScannerView: NSViewRepresentable {
    var onFound: (String) -> Void
    var onError: (String) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(onFound: onFound, onError: onError)
    }

    func makeNSView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        context.coordinator.attach(to: view)
        return view
    }

    func updateNSView(_ nsView: PreviewContainerView, context: Context) {}

    static func dismantleNSView(_ nsView: PreviewContainerView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class PreviewContainerView: NSView {
        var previewLayer: AVCaptureVideoPreviewLayer? {
            didSet {
                oldValue?.removeFromSuperlayer()
                if let layer = previewLayer {
                    self.layer?.addSublayer(layer)
                    layer.frame = bounds
                }
            }
        }

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
            layer?.backgroundColor = NSColor.black.cgColor
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            wantsLayer = true
        }

        override func layout() {
            super.layout()
            previewLayer?.frame = bounds
        }
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        private let onFound: (String) -> Void
        private let onError: (String) -> Void
        private var session: AVCaptureSession?
        private var hasFired = false

        init(onFound: @escaping (String) -> Void, onError: @escaping (String) -> Void) {
            self.onFound = onFound
            self.onError = onError
        }

        func attach(to view: PreviewContainerView) {
            // Requesting camera access when the running app's Info.plist is
            // missing NSCameraUsageDescription causes an immediate crash at
            // the OS level (TCC). Guard against that explicitly so a
            // misconfigured or stale build degrades gracefully instead of
            // taking the whole app down.
            guard Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil else {
                DispatchQueue.main.async { [weak self] in
                    self?.onError("Camera access isn't configured in this build. Rebuild with ./build.sh, or use Upload Image / Manual Entry instead.")
                }
                return
            }

            guard AVCaptureDevice.default(for: .video) != nil else {
                DispatchQueue.main.async { [weak self] in
                    self?.onError("No camera was found on this Mac. Use Upload Image or Manual Entry instead.")
                }
                return
            }

            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .denied, .restricted:
                DispatchQueue.main.async { [weak self] in
                    self?.onError("Camera access is disabled. Enable it in System Settings → Privacy & Security → Camera, then reopen this window.")
                }
                return
            default:
                break
            }

            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard granted else {
                        self?.onError("Camera access was denied. Enable it in System Settings → Privacy & Security → Camera, or use Upload Image instead.")
                        return
                    }
                    self?.startSession(in: view)
                }
            }
        }

        private func startSession(in view: PreviewContainerView) {
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device) else {
                onError("Couldn't start the camera. Use Upload Image or Manual Entry instead.")
                return
            }

            let session = AVCaptureSession()
            let output = AVCaptureMetadataOutput()
            var outputWasAdded = false

            session.beginConfiguration()
            if session.canAddInput(input) {
                session.addInput(input)
            }
            if session.canAddOutput(output) {
                session.addOutput(output)
                outputWasAdded = true
            }
            session.commitConfiguration()

            guard outputWasAdded else {
                onError("Couldn't configure the camera for QR scanning. Use Upload Image or Manual Entry instead.")
                return
            }

            // `availableMetadataObjectTypes` is only populated once the
            // output is actually wired into a committed session — setting
            // `metadataObjectTypes` any earlier (e.g. inside the
            // begin/commitConfiguration block) throws NSInvalidArgumentException
            // because `.qr` isn't in the available set yet.
            output.setMetadataObjectsDelegate(self, queue: .main)
            guard output.availableMetadataObjectTypes.contains(.qr) else {
                onError("This camera doesn't support QR scanning. Use Upload Image or Manual Entry instead.")
                return
            }
            output.metadataObjectTypes = [.qr]

            let previewLayer = AVCaptureVideoPreviewLayer(session: session)
            previewLayer.videoGravity = .resizeAspectFill
            view.previewLayer = previewLayer

            self.session = session
            DispatchQueue.global(qos: .userInitiated).async {
                session.startRunning()
            }
        }

        func stop() {
            session?.stopRunning()
            session = nil
        }

        func metadataOutput(
            _ output: AVCaptureMetadataOutput,
            didOutput metadataObjects: [AVMetadataObject],
            from connection: AVCaptureConnection
        ) {
            guard !hasFired else { return }
            for object in metadataObjects {
                if let readable = object as? AVMetadataMachineReadableCodeObject,
                   readable.type == .qr,
                   let value = readable.stringValue {
                    hasFired = true
                    onFound(value)
                    break
                }
            }
        }
    }
}
