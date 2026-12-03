import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum MacImageError: LocalizedError, Sendable {
    case decodeFailed(String)
    case resizeFailed(String)
    case encodeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .decodeFailed(let name): return "Failed to decode image: \(name)"
        case .resizeFailed(let name): return "Failed to resize image: \(name)"
        case .encodeFailed(let name): return "Failed to encode image: \(name)"
        }
    }
}

public enum MacImageService {

    public static func loadBatchItems(from urls: [URL]) -> [MacImageBatchItem] {
        let fm = FileManager.default
        var results: [MacImageBatchItem] = []

        for rawURL in urls {
            let url = rawURL.standardizedFileURL
            guard MacImageFormat.isSupportedInput(fileName: url.lastPathComponent),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
                continue
            }

            let width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            let height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
            guard width > 0 && height > 0 else { continue }

            let hasExif = (props[kCGImagePropertyExifDictionary] != nil) || (props[kCGImagePropertyGPSDictionary] != nil)
            let attrs = try? fm.attributesOfItem(atPath: url.path)
            let sizeBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

            results.append(
                MacImageBatchItem(
                    url: url,
                    name: url.lastPathComponent,
                    originalSizeBytes: sizeBytes,
                    originalWidth: width,
                    originalHeight: height,
                    hasExif: hasExif
                )
            )
        }
        return results
    }

    public static func processSingleImage(
        item: MacImageBatchItem,
        config: MacImageProcessConfig,
        destinationDirectory: URL
    ) throws -> MacImageBatchItem {
        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        guard let source = CGImageSourceCreateWithURL(item.url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw MacImageError.decodeFailed(item.name)
        }

        let (targetW, targetH) = config.targetDimensions(
            originalWidth: item.originalWidth,
            originalHeight: item.originalHeight
        )

        let resizedImage = try renderResizedImage(cgImage, width: targetW, height: targetH, itemName: item.name)
        let originalMetadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]

        let (utTypeIdentifier, resolvedExt) = resolveDestinationType(for: config.outputFormat)
        let stem = item.url.deletingPathExtension().lastPathComponent
        let outputURL = uniqueImageOutputURL(directory: destinationDirectory, stem: stem, ext: resolvedExt)

        if config.outputFormat == .bmp {
            // Write guaranteed 32-bit BGRA DIB BMP directly for universal compatibility across macOS SDKs
            let bmpData = try encodeBMP32(image: resizedImage)
            try bmpData.write(to: outputURL, options: .atomic)
        } else {
            let mutableData = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(
                mutableData as CFMutableData,
                utTypeIdentifier as CFString,
                1,
                nil
            ) else {
                throw MacImageError.encodeFailed(item.name)
            }

            var options: [CFString: Any] = [:]
            if config.outputFormat.supportsLossyQuality {
                options[kCGImageDestinationLossyCompressionQuality] = Double(max(1, min(100, config.quality))) / 100.0
            }

            if config.preserveExif && config.outputFormat.supportsExif, let originalMetadata {
                for (key, value) in originalMetadata {
                    if key != kCGImagePropertyPixelWidth && key != kCGImagePropertyPixelHeight {
                        options[key] = value
                    }
                }
            } else {
                options[kCGImagePropertyExifDictionary] = kCFNull
                options[kCGImagePropertyGPSDictionary] = kCFNull
                options[kCGImagePropertyIPTCDictionary] = kCFNull
            }

            CGImageDestinationAddImage(destination, resizedImage, options as CFDictionary)
            guard CGImageDestinationFinalize(destination) else {
                throw MacImageError.encodeFailed(item.name)
            }
            try (mutableData as Data).write(to: outputURL, options: .atomic)
        }

        let attrs = try? fm.attributesOfItem(atPath: outputURL.path)
        let outBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

        var updated = item
        updated.actualOutputURL = outputURL
        updated.actualOutputBytes = outBytes
        updated.outputWidth = targetW
        updated.outputHeight = targetH
        return updated
    }

    private static func renderResizedImage(_ image: CGImage, width: Int, height: Int, itemName: String) throws -> CGImage {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw MacImageError.resizeFailed(itemName)
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let output = context.makeImage() else {
            throw MacImageError.resizeFailed(itemName)
        }
        return output
    }

    private static func resolveDestinationType(for format: MacImageFormat) -> (utType: String, ext: String) {
        let supported = (CGImageDestinationCopyTypeIdentifiers() as? [String]) ?? []
        switch format {
        case .jpeg:
            return (UTType.jpeg.identifier, "jpg")
        case .png:
            return (UTType.png.identifier, "png")
        case .heic:
            if supported.contains(UTType.heic.identifier) {
                return (UTType.heic.identifier, "heic")
            }
            return (UTType.jpeg.identifier, "jpg")
        case .webp:
            if supported.contains(UTType.webP.identifier) {
                return (UTType.webP.identifier, "webp")
            }
            return (UTType.tiff.identifier, "tiff")
        case .gif:
            return (UTType.gif.identifier, "gif")
        case .bmp:
            return (UTType.bmp.identifier, "bmp")
        }
    }

    private static func encodeBMP32(image: CGImage) throws -> Data {
        let width = image.width
        let height = image.height
        let bytesPerRow = width * 4
        let pixelDataSize = bytesPerRow * height
        var rgbaPixels = [UInt8](repeating: 0, count: pixelDataSize)

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &rgbaPixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw MacImageError.encodeFailed("BMP")
        }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        let fileSize = 54 + pixelDataSize
        var bmp = Data(capacity: fileSize)

        // BITMAPFILEHEADER (14 bytes)
        bmp.append(contentsOf: [0x42, 0x4D]) // "BM"
        bmp.appendLittleEndianUInt32(UInt32(fileSize))
        bmp.appendLittleEndianUInt32(0)
        bmp.appendLittleEndianUInt32(54)

        // BITMAPINFOHEADER (40 bytes, bottom-up DIB)
        bmp.appendLittleEndianUInt32(40)
        bmp.appendLittleEndianInt32(Int32(width))
        bmp.appendLittleEndianInt32(Int32(height))
        bmp.appendLittleEndianUInt16(1)
        bmp.appendLittleEndianUInt16(32)
        bmp.appendLittleEndianUInt32(0)
        bmp.appendLittleEndianUInt32(UInt32(pixelDataSize))
        bmp.appendLittleEndianInt32(2835)
        bmp.appendLittleEndianInt32(2835)
        bmp.appendLittleEndianUInt32(0)
        bmp.appendLittleEndianUInt32(0)

        // Convert top-down RGBA to bottom-up BGRA
        for row in stride(from: height - 1, through: 0, by: -1) {
            let rowStart = row * bytesPerRow
            for col in 0..<width {
                let offset = rowStart + col * 4
                let r = rgbaPixels[offset]
                let g = rgbaPixels[offset + 1]
                let b = rgbaPixels[offset + 2]
                let a = rgbaPixels[offset + 3]
                bmp.append(contentsOf: [b, g, r, a])
            }
        }
        return bmp
    }

    private static func uniqueImageOutputURL(directory: URL, stem: String, ext: String) -> URL {
        let fm = FileManager.default
        var candidate = directory.appendingPathComponent("\(stem)_arc.\(ext)")
        var index = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(stem)_arc_\(index).\(ext)")
            index += 1
        }
        return candidate
    }
}

private extension Data {
    mutating func appendLittleEndianUInt16(_ value: UInt16) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }

    mutating func appendLittleEndianUInt32(_ value: UInt32) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }

    mutating func appendLittleEndianInt32(_ value: Int32) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }
}
