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
        try checkImageViewport()
    }

    @MainActor
    private static func checkImageViewport() throws {
        _ = NSApplication.shared
        guard let context = CGContext(data: nil, width: 800, height: 600, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let image = context.makeImage() else { throw Failure("创建图片缩放测试位图") }
        let reader = ImageReaderViewController(image: image)
        guard let scroll = reader.view as? NSScrollView else { throw Failure("图片滚动视图") }
        let clip = scroll.contentView

        func resize(width: CGFloat, height: CGFloat) {
            scroll.setFrameSize(CGSize(width: width, height: height))
            scroll.layoutSubtreeIfNeeded()
            reader.viewDidLayout()
        }
        func near(_ first: CGFloat, _ second: CGFloat) -> Bool { abs(first - second) < 0.001 }
        func topLeft() -> CGPoint {
            CGPoint(x: clip.bounds.minX, y: clip.isFlipped ? clip.bounds.minY : clip.bounds.maxY)
        }
        func samePoint(_ first: CGPoint, _ second: CGPoint) -> Bool {
            near(first.x, second.x) && near(first.y, second.y)
        }
        func wheel(_ delta: Int32, control: Bool) throws -> NSEvent {
            guard let cg = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1,
                                   wheel1: delta, wheel2: 0, wheel3: 0) else { throw Failure("构造滚轮事件") }
            cg.flags = control ? .maskControl : []
            cg.location = CGPoint(x: 160, y: -150)
            guard let event = NSEvent(cgEvent: cg) else { throw Failure("转换滚轮事件") }
            return event
        }

        resize(width: 800, height: 600)
        try require(near(scroll.magnification, 1), "图片初始适应")
        let initialOrigin = topLeft()
        resize(width: 600, height: 400)
        try require(near(scroll.magnification, 1) && samePoint(topLeft(), initialOrigin), "缩窗保留尺寸和位置")
        resize(width: 1000, height: 500)
        try require(near(scroll.magnification, 1) && samePoint(topLeft(), initialOrigin), "仅宽度超过图片时保留尺寸和位置")
        resize(width: 1000, height: 750)
        try require(near(scroll.magnification, 1.25), "双轴有余量时等比放大")
        resize(width: 600, height: 400)
        try require(near(scroll.magnification, 1.25), "缩窗保留自动放大的倍率")
        clip.scroll(to: CGPoint(x: 120, y: 100))
        let scrolledOrigin = topLeft()
        resize(width: 500, height: 350)
        try require(samePoint(topLeft(), scrolledOrigin), "缩窗保留已滚动的局部位置")

        let up = try wheel(-1, control: true)
        let anchor = clip.convert(up.locationInWindow, from: nil)
        scroll.scrollWheel(with: up)
        try require(near(scroll.magnification, 1.5), "Ctrl + 滚轮放大")
        try require(samePoint(clip.convert(up.locationInWindow, from: nil), anchor), "滚轮缩放保留指针下的图像坐标")
        scroll.scrollWheel(with: try wheel(1, control: true))
        try require(near(scroll.magnification, 1.25), "Ctrl + 滚轮缩小")
        scroll.scrollWheel(with: try wheel(1, control: false))
        try require(near(scroll.magnification, 1.25), "普通滚轮保持倍率")

        reader.resetZoom()
        try require(near(scroll.magnification, 350.0 / 600), "重置缩放")
        let centeredOrigin = topLeft()
        resize(width: 400, height: 300)
        try require(samePoint(topLeft(), centeredOrigin), "裁切带留白图片时保留原相对位置")
        resize(width: 1200, height: 900)
        reader.resetZoom()
        try require(near(scroll.magnification, 1), "小图重置为原始尺寸")
        resize(width: 1100, height: 800)
        try require(near(scroll.magnification, 1), "缩窗仍有余量时保持倍率")
        resize(width: 400, height: 300)
        reader.resetZoom()
        resize(width: 500, height: 300)
        guard let doubleClick = NSEvent.mouseEvent(with: .leftMouseDown, location: CGPoint(x: 100, y: 100),
                                                   modifierFlags: [], timestamp: 0, windowNumber: 0,
                                                   context: nil, eventNumber: 1, clickCount: 2, pressure: 1)
        else { throw Failure("构造双击事件") }
        scroll.documentView?.mouseDown(with: doubleClick)
        try require(near(scroll.magnification, 1), "单轴扩大后双击切换原始尺寸")
        scroll.documentView?.mouseDown(with: doubleClick)
        try require(near(scroll.magnification, 0.5), "再次双击适应窗口")

        // Use a real, undisplayed window to test the screen-coordinate geometry.
        let window = NSWindow(contentRect: CGRect(x: 100, y: 100, width: 500, height: 350),
                              styleMask: [.borderless, .resizable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentViewController = reader
        func resizeWindow(to frame: CGRect) {
            window.setFrame(frame, display: false)
            window.contentView?.layoutSubtreeIfNeeded()
            reader.viewDidLayout()
        }
        func screenOrigin() -> CGPoint {
            window.convertPoint(toScreen: clip.convert(.zero, to: nil))
        }
        resizeWindow(to: CGRect(x: 100, y: 100, width: 500, height: 350))
        reader.zoomIn()
        reader.zoomIn()
        clip.scroll(to: CGPoint(x: 50, y: 60))
        let originalScale = scroll.magnification
        let originalScreenOrigin = screenOrigin()
        scroll.viewWillStartLiveResize()
        resizeWindow(to: CGRect(x: 160, y: 100, width: 440, height: 350))
        try require(samePoint(screenOrigin(), originalScreenOrigin), "拖动窗口左边保持图片屏幕位置")
        resizeWindow(to: CGRect(x: 160, y: 100, width: 440, height: 300))
        try require(samePoint(screenOrigin(), originalScreenOrigin), "拖动窗口上边保持图片屏幕位置")
        resizeWindow(to: CGRect(x: 160, y: 150, width: 440, height: 250))
        try require(samePoint(screenOrigin(), originalScreenOrigin), "拖动窗口下边保持图片屏幕位置")
        resizeWindow(to: CGRect(x: 160, y: 150, width: 400, height: 250))
        try require(samePoint(screenOrigin(), originalScreenOrigin), "拖动窗口右边保持图片屏幕位置")
        resizeWindow(to: CGRect(x: 120, y: 150, width: 440, height: 250))
        try require(samePoint(screenOrigin(), originalScreenOrigin), "向左扩大窗口保持图片屏幕位置")
        resizeWindow(to: CGRect(x: 120, y: 150, width: 440, height: 300))
        try require(samePoint(screenOrigin(), originalScreenOrigin), "向上扩大窗口保持图片屏幕位置")
        try require(near(scroll.magnification, originalScale), "四边裁切保留倍率")
        scroll.viewDidEndLiveResize()
        window.setFrameOrigin(CGPoint(x: 200, y: 180))
        try require(samePoint(screenOrigin(), CGPoint(x: originalScreenOrigin.x + 80, y: originalScreenOrigin.y + 30)),
                    "拖动整个窗口时图片随窗口移动")
        scroll.viewWillStartLiveResize()
        resizeWindow(to: CGRect(x: 200, y: 180, width: 1000, height: 750))
        try require(near(scroll.magnification, 1.25), "实时调整中双轴有余量时等比放大")
        let enlargedOrigin = screenOrigin()
        scroll.viewDidEndLiveResize()
        try require(samePoint(screenOrigin(), enlargedOrigin), "自动放大结束时保持图片新位置")
        guard let enter = NSEvent.enterExitEvent(with: .mouseEntered, location: .zero, modifierFlags: [],
                                                 timestamp: 0, windowNumber: 0, context: nil,
                                                 eventNumber: 1, trackingNumber: 1, userData: nil),
              let exit = NSEvent.enterExitEvent(with: .mouseExited, location: .zero, modifierFlags: [],
                                                timestamp: 0, windowNumber: 0, context: nil,
                                                eventNumber: 2, trackingNumber: 1, userData: nil)
        else { throw Failure("构造鼠标进入和离开事件") }
        let scrollers = scroll.subviews.compactMap { $0 as? NSScroller }
        guard let horizontal = scrollers.first(where: { $0.frame.width > $0.frame.height }),
              let vertical = scrollers.first(where: { $0.frame.height > $0.frame.width })
        else { throw Failure("横向与竖向滚动条") }
        scroll.mouseEntered(with: enter)
        try require(horizontal.isHidden && vertical.isHidden, "图片完整显示时悬停隐藏滚动条")
        resizeWindow(to: CGRect(x: 200, y: 180, width: 500, height: 350))
        scroll.mouseExited(with: exit)
        let beforeHover = clip.bounds
        scroll.mouseEntered(with: enter)
        try require(!horizontal.isHidden && !vertical.isHidden, "悬停显示两个滚动条")
        try require(clip.bounds == beforeHover, "显示滚动条不改变图片的视口")
        try require(horizontal.knobProportion < 1 && vertical.knobProportion < 1, "滚动条滑块比例随视口变化")
        let horizontalPoint = scroll.convert(CGPoint(x: horizontal.frame.midX, y: horizontal.frame.midY), to: scroll.superview)
        let verticalPoint = scroll.convert(CGPoint(x: vertical.frame.midX, y: vertical.frame.midY), to: scroll.superview)
        let horizontalHit = scroll.hitTest(horizontalPoint)
        let verticalHit = scroll.hitTest(verticalPoint)
        try require(horizontalHit === horizontal && verticalHit === vertical, "鼠标命中叠放的两条滚动条")
        horizontal.doubleValue = 0.5
        _ = horizontal.sendAction(horizontal.action, to: horizontal.target)
        try require(near(clip.bounds.minX, clip.documentRect.midX - clip.bounds.width / 2), "横向滚动条可操作")
        vertical.doubleValue = 0.5
        _ = vertical.sendAction(vertical.action, to: vertical.target)
        try require(near(clip.bounds.minY, clip.documentRect.midY - clip.bounds.height / 2), "竖向滚动条可操作")
        let afterScroll = clip.bounds
        scroll.mouseExited(with: exit)
        try require(horizontal.isHidden && vertical.isHidden && clip.bounds == afterScroll, "移出后隐藏滚动条且保留视口")
        resizeWindow(to: CGRect(x: 200, y: 180, width: 1000, height: 350))
        reader.resetZoom()
        reader.zoomIn()
        scroll.mouseEntered(with: enter)
        try require(horizontal.isHidden && !vertical.isHidden, "单轴可滚动时只显示对应滚动条")
        print("PASS image resize from all edges, screen and scroll position, Ctrl+wheel zoom, pointer anchor, reset zoom")
        print("PASS image scrollbar hover visibility, viewport stability, horizontal and vertical scrolling")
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
