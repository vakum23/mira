import Foundation
import SwiftData
import MiraModel
#if canImport(ImageIO)
import ImageIO
import UniformTypeIdentifiers
#endif

/// Every photo Mira keeps goes through here: a JPEG no longer than `longSide` pixels on its long
/// side, at scale 1 on every device, so one photo is a few hundred kB in CloudKit, not a raw
/// multi-MB camera file (library review, architect #3). Picture bytes that can't be read are
/// not kept.
public enum PhotoShrink {
    /// The long side of a kept photo, in pixels.
    public static let longSide = 1200
    /// The long side of a widget's thumbnail, in pixels.
    public static let thumbSide = 300

    /// Bytes to store, or nil when they aren't a picture.
    public static func shrink(_ data: Data, longSide: Int = PhotoShrink.longSide, quality: Double = 0.8) -> Data? {
        #if canImport(ImageIO)
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longSide,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
        #else
        return data
        #endif
    }

    /// A small picture for a widget, which has little memory to decode a full photo in.
    public static func thumbnail(_ data: Data?) -> Data? {
        data.flatMap { shrink($0, longSide: thumbSide, quality: 0.75) }
    }

    /// Whether stored bytes are bigger than Mira keeps now, in size or in pixels.
    public static func isOversized(_ data: Data) -> Bool {
        if data.count > 600_000 { return true }
        #if canImport(ImageIO)
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return false }
        let w = p[kCGImagePropertyPixelWidth] as? Int ?? 0, h = p[kCGImagePropertyPixelHeight] as? Int ?? 0
        return max(w, h) > longSide
        #else
        return false
        #endif
    }
}

extension Commands {
    /// Photos saved before they were shrunk, made small a few at a time, so older libraries
    /// stop sending big pictures to every device. Returns how many it shrank.
    @discardableResult
    public func shrinkOldPhotos(limit: Int = 20) -> Int {
        let items = (try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.photo != nil }))) ?? []
        var done = 0
        for item in items where done < limit {
            guard let data = item.photo, PhotoShrink.isOversized(data) else { continue }
            if let small = PhotoShrink.shrink(data), small.count < data.count { item.photo = small; done += 1 }
        }
        if done > 0 { try? context.save() }
        return done
    }
}
