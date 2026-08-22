import AppKit
import Vision

/// Decodes a QR code payload out of an uploaded image file (screenshot,
/// exported PNG/JPG from an authenticator app, photo of a printed code, etc).
enum QRImageDecoder {
    static func decode(imageURL: URL) -> String? {
        guard let image = NSImage(contentsOf: imageURL) else { return nil }
        return decode(image: image)
    }

    static func decode(image: NSImage) -> String? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        return decode(cgImage: cgImage)
    }

    static func decode(cgImage: CGImage) -> String? {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let observations = request.results else { return nil }
        return observations.first?.payloadStringValue
    }
}
