import SwiftUI
import ImageIO
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Picture bytes to something a view can show or read, the same on iPhone, iPad and Mac
/// (Mac review 23). Built on ImageIO, which both platforms share, so the two never drift:
/// photos are turned upright and drawn at scale 1 everywhere. Shrinking to keep is `PhotoShrink`.
public enum PlatformImage {
    /// The picture, upright, as raw pixels (for reading text in it); nil when it isn't a picture.
    /// `longSide` caps its size in pixels; nil keeps it full size.
    public static func cgImage(_ data: Data, longSide: Int? = nil) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else { return nil }
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // A phone photo is stored sideways with a note saying which way is up: apply it.
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        if let longSide {
            options[kCGImageSourceThumbnailMaxPixelSize] = longSide
        } else if let p = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            let w = p[kCGImagePropertyPixelWidth] as? Int ?? 0, h = p[kCGImagePropertyPixelHeight] as? Int ?? 0
            options[kCGImageSourceThumbnailMaxPixelSize] = max(w, h, 1)
        }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// The picture as a SwiftUI image; nil when there are no bytes or they aren't a picture.
    public static func image(_ data: Data?) -> Image? {
        guard let data, let cg = cgImage(data) else { return nil }
        return Image(decorative: cg, scale: 1)
    }
}

/// The one way to put text on the clipboard.
public enum Clipboard {
    @MainActor public static func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #elseif os(iOS)
        UIPasteboard.general.string = text
        #endif
    }
}
