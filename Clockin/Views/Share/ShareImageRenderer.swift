import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Pictures to share are drawn at 3x whatever the screen, so the same card
/// gives the same file on every device.
enum ShareImageRenderer {
    static let scale: CGFloat = 3

    @MainActor
    static func render(_ content: some View) -> (png: Data, image: CGImage)? {
        let renderer = ImageRenderer(content:
            content
                .environment(\.displayScale, scale)
                .environment(\.colorScheme, .dark)
                .environment(\.dynamicTypeSize, .large)
                .environment(\.locale, AppLanguage.locale))
        renderer.scale = scale
        renderer.isOpaque = true
        guard let image = renderer.cgImage else { return nil }
        #if canImport(UIKit)
        guard let data = UIImage(cgImage: image).pngData() else { return nil }
        #else
        guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return nil }
        #endif
        return (data, image)
    }

    /// Writes the picture where the share sheet can hand it on as a file
    /// with a readable name (Messages and Mail show that name).
    static func file(named name: String, png: Data) -> URL? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Clockin-share", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        return (try? png.write(to: url, options: .atomic)) == nil ? nil : url
    }
}
