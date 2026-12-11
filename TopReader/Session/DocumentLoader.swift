import Foundation
import ImageIO
import PDFKit
import TopReaderCore
import UniformTypeIdentifiers

// The loader gives ownership of each PDFDocument to the main actor after inspection.
// PDFKit objects are never shared between concurrent loads.
enum LoadedDocumentContent: @unchecked Sendable {
    case image(CGImage)
    case pdf(PDFDocument)
    case text(String)
    case markdown(source: String, html: String)

    var imageSize: CGSize? {
        guard case let .image(image) = self else { return nil }
        return CGSize(width: image.width, height: image.height)
    }
}

enum DocumentLoader {
    private static let textLimit = 50_000_000
    private static let maxImagePixels = 100_000_000
    private static let maxDecodedImageBytes = 512 * 1024 * 1024

    static func load(url: URL, kind: DocumentKind) async throws -> LoadedDocumentContent {
        let worker = Task.detached(priority: .userInitiated) {
            try read(url: url, kind: kind)
        }
        return try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    static func read(url: URL, kind: DocumentKind) throws -> LoadedDocumentContent {
        let name = url.lastPathComponent
        let fileURL = URL(fileURLWithPath: url.path).resolvingSymlinksInPath()
        try Task.checkCancellation()
        do {
            let values = try fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true else { throw DocumentError.fileNotFound(fileName: name) }
            let file = try FileHandle(forReadingFrom: fileURL)
            defer { try? file.close() }

            switch kind {
            case .image:
                return .image(try loadImage(url: fileURL, name: name))
            case .pdf:
                guard let document = PDFDocument(url: fileURL) else {
                    throw DocumentError.corruptedOrUnreadable(fileName: name)
                }
                guard !document.isLocked else { throw DocumentError.passwordProtectedPDF(fileName: name) }
                guard document.pageCount > 0 else { throw DocumentError.corruptedOrUnreadable(fileName: name) }
                return .pdf(document)
            case .text, .markdown:
                guard (values.fileSize ?? 0) <= textLimit else {
                    throw DocumentError.resourceLimitExceeded(fileName: name)
                }
                let data = try file.read(upToCount: textLimit + 1) ?? Data()
                guard data.count <= textLimit else { throw DocumentError.resourceLimitExceeded(fileName: name) }
                let text = try TextEncodingDetector.decode(data, fileName: name)
                try Task.checkCancellation()
                return kind == .text ? .text(text) : .markdown(source: text, html: MarkdownHTMLRenderer.render(text))
            }
        } catch let error as DocumentError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as NSError {
            throw classify(error, name: name)
        }
    }

    private static func classify(_ error: NSError, name: String) -> DocumentError {
        if error.domain == NSCocoaErrorDomain {
            switch error.code {
            case NSFileReadNoSuchFileError, NSFileNoSuchFileError: return .fileNotFound(fileName: name)
            case NSFileReadNoPermissionError, NSFileWriteNoPermissionError: return .permissionDenied(fileName: name)
            default: break
            }
        }
        let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError ?? error
        if underlying.domain == NSPOSIXErrorDomain {
            switch underlying.code {
            case Int(ENOENT): return .fileNotFound(fileName: name)
            case Int(EACCES), Int(EPERM): return .permissionDenied(fileName: name)
            default: break
            }
        }
        return .corruptedOrUnreadable(fileName: name)
    }

    private static func loadImage(url: URL, name: String) throws -> CGImage {
        let invalid = DocumentError.corruptedOrUnreadable(fileName: name)
        let uncached = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, uncached),
              let identifier = CGImageSourceGetType(source) as String?,
              [UTType.png.identifier, UTType.jpeg.identifier, UTType.heic.identifier].contains(identifier),
              let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = metadata[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = metadata[kCGImagePropertyPixelHeight] as? Int, height > 0 else { throw invalid }
        let depth = (metadata[kCGImagePropertyDepth] as? Int ?? 8) > 8 ? 8 : 4
        guard width <= maxImagePixels / height,
              width <= maxDecodedImageBytes / depth / height else {
            throw DocumentError.resourceLimitExceeded(fileName: name)
        }
        try Task.checkCancellation()

        let orientation = metadata[kCGImagePropertyOrientation] as? Int ?? 1
        let decoded: CGImage?
        if orientation == 1 {
            decoded = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        } else {
            decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: max(width, height),
                kCGImageSourceShouldCacheImmediately: true
            ] as CFDictionary)
        }
        guard let image = decoded, image.bytesPerRow <= maxDecodedImageBytes / image.height else {
            if decoded == nil { throw invalid }
            throw DocumentError.resourceLimitExceeded(fileName: name)
        }
        return image
    }
}
