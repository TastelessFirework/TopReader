import Foundation
import UniformTypeIdentifiers

public enum DocumentKind: Sendable {
    case image, pdf, text, markdown
}

public enum FileTypeDetector {
    public static let allowedContentTypes: [UTType] = [
        .png, .jpeg, .heic, .pdf, .plainText,
        UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
    ]

    public static func kind(for url: URL) -> DocumentKind? {
        guard url.isFileURL else { return nil }
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "heic": return .image
        case "pdf": return .pdf
        case "txt": return .text
        case "md", "markdown": return .markdown
        default: return nil
        }
    }

    public static func canonicalPath(for url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }

    public static func kind(for contentType: UTType) -> DocumentKind? {
        let extensions = Set(contentType.tags[.filenameExtension, default: []].map { $0.lowercased() })
        if contentType.conforms(to: .png) || contentType.conforms(to: .jpeg) ||
            contentType.conforms(to: .heic) || !extensions.isDisjoint(with: ["png", "jpg", "jpeg", "heic"]) {
            return .image
        }
        if contentType.conforms(to: .pdf) || extensions.contains("pdf") {
            return .pdf
        }
        if ["net.daringfireball.markdown", "public.markdown"].contains(contentType.identifier.lowercased()) ||
            !extensions.isDisjoint(with: ["md", "markdown"]) {
            return .markdown
        }
        if contentType == .plainText || extensions.contains("txt") {
            return .text
        }
        return nil
    }

    public static func containsSupportedContentType(_ contentTypes: [UTType]) -> Bool {
        contentTypes.contains { kind(for: $0) != nil }
    }
}
