import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import TopReaderCore
import UniformTypeIdentifiers

@main
struct DocumentSmoke {
    static func main() async {
        do {
            try await run()
        } catch {
            FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    @MainActor
    private static func run() async throws {
        let fixtures = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: fixtures, withIntermediateDirectories: true)

        let transparent = fixtures.appendingPathComponent("Transparent.png")
        let longImage = fixtures.appendingPathComponent("Long.png")
        let jpeg = fixtures.appendingPathComponent("Rotated.jpg")
        let heic = fixtures.appendingPathComponent("Photo.heic")
        let pdf = fixtures.appendingPathComponent("Guide.pdf")
        let lockedPDF = fixtures.appendingPathComponent("Locked.pdf")
        let text = fixtures.appendingPathComponent("Notes.txt")
        let chinese = fixtures.appendingPathComponent("Chinese-GB18030.txt")
        let markdown = fixtures.appendingPathComponent("Readme.md")

        try writeImage(to: transparent, type: .png, width: 240, height: 160, alpha: true)
        try writeImage(to: longImage, type: .png, width: 80, height: 12_030)
        try writeImage(to: jpeg, type: .jpeg, width: 200, height: 100, orientation: 6)
        if !FileManager.default.fileExists(atPath: heic.path) {
            try writeImage(to: heic, type: .heic, width: 256, height: 128)
        }
        try writePDF(to: pdf, pages: 3)
        try writePDF(to: lockedPDF, pages: 1, password: "sample-password")
        try String(repeating: "TopReader 查找测试\n", count: 180).write(to: text, atomically: true, encoding: .utf8)
        try Data([0xD6, 0xD0, 0xCE, 0xC4]).write(to: chinese)
        try """
        # TopReader

        [跳到下面](#details) · [外部链接](https://example.com)

        - [x] Markdown 渲染
        - [ ] 切换源文

        | 格式 | 示例 |
        | :--- | ---: |
        | 文本 | 中文 |
        | 代码 | `⌘R` |

        图片占位：![远程图片](https://example.com/image.png)

        \(String(repeating: "\n- Markdown 阅读位置测试\n", count: 60))

        ## Details

        <details><summary>展开查看</summary>离线阅读</details>
        """.write(to: markdown, atomically: true, encoding: .utf8)

        try require(load(transparent).imageSize == CGSize(width: 240, height: 160), "透明 PNG")
        try require(load(longImage).imageSize == CGSize(width: 80, height: 12_030), "长图 PNG")
        try require(load(jpeg).imageSize == CGSize(width: 100, height: 200), "JPEG EXIF 方向")
        try require(load(heic).imageSize == CGSize(width: 256, height: 128), "HEIC")
        guard case let .pdf(document) = try load(pdf) else { throw Failure("PDF 加载") }
        try require(document.pageCount == 3, "PDF 页数")
        try require(document.page(at: 0)?.string?.contains("TopReader") == true, "PDF 文本层")
        guard case let .text(string) = try load(chinese) else { throw Failure("GB18030 加载") }
        try require(string == "中文", "GB18030 解码")
        guard case let .markdown(source, html) = try load(markdown) else { throw Failure("Markdown 加载") }
        try require(source.hasPrefix("# TopReader") && html.contains("<table>") && html.contains("href=\"#details\""), "Markdown 内容")
        try checkMarkdownPreview(html)
        let alias = fixtures.appendingPathComponent("Notes-Link.txt")
        if !FileManager.default.fileExists(atPath: alias.path) {
            try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: text)
        }
        try require(FileTypeDetector.canonicalPath(for: alias) == FileTypeDetector.canonicalPath(for: text), "符号链接去重")
        guard case .text = try load(alias) else { throw Failure("符号链接读取") }
        print("PASS PNG (alpha and 12,030 px long), orientation-corrected JPEG, HEIC, PDF, TXT, GB18030, Markdown, symlink")

        try expect(.passwordProtectedPDF(fileName: lockedPDF.lastPathComponent), url: lockedPDF)
        let broken = fixtures.appendingPathComponent("Corrupted.pdf")
        try Data("invalid PDF".utf8).write(to: broken)
        try expect(.corruptedOrUnreadable(fileName: broken.lastPathComponent), url: broken)
        let binary = fixtures.appendingPathComponent("Binary.txt")
        try Data([0, 0x89, 0x00, 0xFF, 0x67]).write(to: binary)
        try expect(.binaryOrInvalidText(fileName: binary.lastPathComponent), url: binary)
        let unsupported = fixtures.appendingPathComponent("Unsupported.json")
        try Data("{}".utf8).write(to: unsupported)
        try expect(.unsupportedFormat(fileName: unsupported.lastPathComponent), url: unsupported)
        let missing = fixtures.appendingPathComponent("Missing.pdf")
        try expect(.fileNotFound(fileName: missing.lastPathComponent), url: missing)
        try expect(.fileNotFound(fileName: fixtures.lastPathComponent), url: fixtures, kind: .text)

        let limits = fixtures.deletingLastPathComponent().appendingPathComponent(".topreader-smoke-limits", isDirectory: true)
        try FileManager.default.createDirectory(at: limits, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: limits) }
        let denied = limits.appendingPathComponent("Denied.txt")
        try Data("denied".utf8).write(to: denied)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: denied.path)
        try expect(.permissionDenied(fileName: denied.lastPathComponent), url: denied)
        let oversized = limits.appendingPathComponent("Oversized.txt")
        try Data().write(to: oversized)
        let file = try FileHandle(forWritingTo: oversized)
        try file.truncate(atOffset: 50_000_001)
        try file.close()
        try expect(.resourceLimitExceeded(fileName: oversized.lastPathComponent), url: oversized)
        print("PASS locked PDF, corrupted PDF, binary TXT, unsupported file, missing file, directory, permission denial, resource limit")

        let reloadURL = limits.appendingPathComponent("Reload.txt")
        try Data("version one".utf8).write(to: reloadURL)
        let session = DocumentSession(kind: .text, access: FileAccessHandle(url: reloadURL))
        let first = try await session.read()
        session.store(first)
        try Data("version two".utf8).write(to: reloadURL, options: .atomic)
        let second = try await session.read()
        session.store(second)
        try FileManager.default.removeItem(at: reloadURL)
        do {
            _ = try await session.read()
            throw Failure("重载丢失文件应报错")
        } catch DocumentError.fileNotFound {}
        guard case .text("version two") = session.content else { throw Failure("失败后保留旧快照") }
        session.close()
        session.close()
        try require(session.content == nil && session.isClosed, "关闭后释放快照")
        print("PASS atomic reload, old snapshot on reload failure, idempotent session close")
    }

    @MainActor
    private static func checkMarkdownPreview(_ html: String) throws {
        let preview = try NativeMarkdownPreview(html: html)
        let storage = NSTextStorage(attributedString: preview.content)
        let text = storage.string as NSString
        func style(at word: String) throws -> NSParagraphStyle {
            let index = text.range(of: word).location
            guard index != NSNotFound,
                  let style = storage.attribute(.paragraphStyle, at: index, effectiveRange: nil) as? NSParagraphStyle
            else { throw Failure("Markdown 缺少段落 \(word)") }
            return style
        }
        try require(text.contains("\t☑\tMarkdown 渲染") && text.contains("\t☐\t切换源文"), "任务列表只显示一个勾选框")
        try require(preview.anchors["details"] == text.range(of: "Details").location, "任务列表后的锚点偏移")
        let right = try style(at: "示例")
        guard let rule = try style(at: "TopReader").textBlocks.first,
              let cell = right.textBlocks.last as? NSTextTableBlock else { throw Failure("Markdown 标题线或表格缺失") }
        try require(rule.width(for: .border, edge: .maxY) > 0 && right.alignment == .right, "标题线与表格右对齐")

        let layout = NSLayoutManager()
        let container = NSTextContainer()
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        for width in [280.0, 800.0] {
            container.containerSize = CGSize(width: width, height: .greatestFiniteMagnitude)
            layout.ensureLayout(for: container)
            let heading = layout.boundsRect(for: rule, at: 0, effectiveRange: nil)
            let glyph = layout.glyphIndexForCharacter(at: text.range(of: "示例").location)
            let column = layout.boundsRect(for: cell, at: glyph, effectiveRange: nil)
            try require(abs(heading.width - width) < 1 && abs(column.maxX - heading.maxX) < 2, "表格随正文宽度调整")
        }

        let nested = try NativeMarkdownPreview(html: MarkdownHTMLRenderer.render("""
        # 标题 🌙

        > > ```swift
        > > let x = "<tag>"
        > >
        > >     print(x)
        > > ```

        ---

        ## 标题
        """))
        let body = nested.content.string as NSString
        let code = body.range(of: "let x = \"<tag>\"\n\n    print(x)")
        try require(code.location != NSNotFound, "嵌套引用的代码缩进与空行")
        let paragraph = nested.content.attribute(.paragraphStyle, at: code.location, effectiveRange: nil) as? NSParagraphStyle
        try require(paragraph?.textBlocks.count == 3, "两级引用与代码块")
        try require(nested.anchors["标题-1"] == body.range(of: "标题", options: .backwards).location, "重复中文标题锚点")
        print("PASS Markdown typography, task lists, responsive tables, nested code, heading anchors")
    }

    private static func load(_ url: URL, kind: DocumentKind? = nil) throws -> LoadedDocumentContent {
        guard let kind = kind ?? FileTypeDetector.kind(for: url) else {
            throw DocumentError.unsupportedFormat(fileName: url.lastPathComponent)
        }
        return try DocumentLoader.read(url: url, kind: kind)
    }

    private static func expect(_ expected: DocumentError, url: URL, kind: DocumentKind? = nil) throws {
        do {
            _ = try load(url, kind: kind)
            throw Failure("加载应失败：\(url.lastPathComponent)")
        } catch let error as DocumentError {
            try require(error == expected, "\(url.lastPathComponent)：\(error)")
        }
    }

    private static func require(_ check: @autoclosure () throws -> Bool, _ name: String) throws {
        if try !check() { throw Failure(name) }
    }

    private static func writeImage(
        to url: URL, type: UTType, width: Int, height: Int, alpha: Bool = false, orientation: Int = 1
    ) throws {
        let layout = alpha ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: layout.rawValue),
              let writer = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else {
            throw Failure("生成 \(url.lastPathComponent)")
        }
        if !alpha {
            context.setFillColor(red: 0.80, green: 0.90, blue: 0.99, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        context.setFillColor(red: 0.12, green: 0.40, blue: 0.72, alpha: alpha ? 0.55 : 1)
        for offset in stride(from: 0, to: height, by: 84) {
            context.fill(CGRect(x: 14, y: offset, width: width - 28, height: min(height - offset, 48)))
        }
        guard let image = context.makeImage() else { throw Failure("图片快照") }
        CGImageDestinationAddImage(writer, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        try require(CGImageDestinationFinalize(writer), "写入 \(url.lastPathComponent)")
    }

    private static func writePDF(to url: URL, pages: Int, password: String? = nil) throws {
        var media = CGRect(x: 0, y: 0, width: 420, height: 660)
        let options: [CFString: Any] = password.map {
            [kCGPDFContextUserPassword: $0, kCGPDFContextOwnerPassword: $0]
        } ?? [:]
        guard let context = CGContext(url as CFURL, mediaBox: &media, options as CFDictionary) else {
            throw Failure("生成 PDF 样例")
        }
        for index in 1...pages {
            context.beginPDFPage(nil)
            let title = NSAttributedString(string: "TopReader Sample PDF - Page \(index)", attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 21, nil)
            ])
            context.textPosition = CGPoint(x: 30, y: 596)
            CTLineDraw(CTLineCreateWithAttributedString(title), context)
            context.endPDFPage()
        }
        context.closePDF()
    }

    private struct Failure: LocalizedError {
        let name: String
        init(_ name: String) { self.name = name }
        var errorDescription: String? { name }
    }
}
