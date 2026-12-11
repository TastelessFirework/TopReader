import Foundation
import Testing
import TopReaderCore
import UniformTypeIdentifiers

struct FileTypeDetectorTests {
    @Test func recognizesSupportedContentTypes() {
        for type: UTType in [.png, .jpeg, .heic] {
            #expect(FileTypeDetector.kind(for: type) == .image)
        }
        #expect(FileTypeDetector.kind(for: .pdf) == .pdf)
        #expect(FileTypeDetector.kind(for: .plainText) == .text)
    }

    @Test func recognizesMarkdownIdentifiersAndDynamicExtensionTags() throws {
        for identifier in ["net.daringfireball.markdown", "public.markdown"] {
            let type = UTType(importedAs: identifier, conformingTo: .plainText)
            #expect(FileTypeDetector.kind(for: type) == .markdown)
        }

        let base = UTType(importedAs: "org.topreader.tests.markdown-base", conformingTo: .plainText)
        for filenameExtension in ["MD", "MARKDOWN"] {
            let type = try #require(UTType(filenameExtension: filenameExtension, conformingTo: base))
            #expect(type.isDynamic)
            #expect(FileTypeDetector.kind(for: type) == .markdown)
        }
    }

    @Test func rejectsUnsupportedContentTypes() {
        let unsupported: [UTType] = [
            .json, .swiftSource, .html, .xml, .yaml, .sourceCode, .shellScript,
            .folder, .directory, .package, .zip, .gif, .webP, .mpeg4Movie, .mp3, .data
        ]
        for type in unsupported {
            #expect(FileTypeDetector.kind(for: type) == nil)
        }
    }

    @Test func detectsSupportedTypesInMixedSelections() {
        #expect(FileTypeDetector.containsSupportedContentType([.folder, .json, .pdf]))
        #expect(!FileTypeDetector.containsSupportedContentType([.folder, .json, .gif]))
        #expect(!FileTypeDetector.containsSupportedContentType([]))
    }

    @Test func distinguishesSupportedExtensions() {
        for name in ["a.PNG", "a.jpg", "a.JPEG", "a.heic"] {
            #expect(FileTypeDetector.kind(for: URL(fileURLWithPath: name)) == .image)
        }
        #expect(FileTypeDetector.kind(for: URL(fileURLWithPath: "a.PdF")) == .pdf)
        #expect(FileTypeDetector.kind(for: URL(fileURLWithPath: "a.TXT")) == .text)
        for name in ["a.MD", "a.markdown"] {
            #expect(FileTypeDetector.kind(for: URL(fileURLWithPath: name)) == .markdown)
        }
        for name in ["a.json", "a.swift", "a.gif", "a"] {
            #expect(FileTypeDetector.kind(for: URL(fileURLWithPath: name)) == nil)
        }
        #expect(FileTypeDetector.kind(for: URL(string: "https://example.com/a.pdf")!) == nil)
    }

    @Test func canonicalPathSurvivesSymlinksAndAtomicReplacement() throws {
        let files = FileManager.default
        let temporary = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: temporary, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: temporary) }
        let document = temporary.appendingPathComponent("book.txt")
        try Data("first".utf8).write(to: document)
        let alias = temporary.appendingPathComponent("alias.txt")
        try files.createSymbolicLink(at: alias, withDestinationURL: document)
        let path = FileTypeDetector.canonicalPath(for: document)
        #expect(FileTypeDetector.canonicalPath(for: alias) == path)
        try Data("second".utf8).write(to: document, options: .atomic)
        #expect(FileTypeDetector.canonicalPath(for: document) == path)
        #expect(FileTypeDetector.canonicalPath(for: alias) == path)
    }
}
