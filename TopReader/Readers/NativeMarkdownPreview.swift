import AppKit

@MainActor
struct NativeMarkdownPreview {
    static let anchorScheme = "topreader-preview"
    let content: NSAttributedString
    let anchors: [String: Int]

    init(html: String) throws {
        // Only the app's sanitized HTML reaches this importer. Temporary links carry
        // the block boundaries that AppKit would otherwise discard.
        let prepared = html
            .replacingOccurrences(of: #"(<h[1-6] id="([^"]+)">)"#,
                                  with: #"$1<a href="topreader-preview://heading/$2">&#x2063;</a>"#,
                                  options: .regularExpression)
            .replacingOccurrences(of: ##"href="#([^"]*)""##,
                                  with: ##"href="topreader-preview://jump/#$1""##,
                                  options: .regularExpression)
            .replacingOccurrences(of: "<details>", with: "<details open>")
            .replacingOccurrences(of: "<pre>", with: #"<pre><a href="topreader-preview://code">"#)
            .replacingOccurrences(of: "</pre>", with: "</a></pre>")
            .replacingOccurrences(of: "<hr>", with: #"<p><a href="topreader-preview://rule">&#x2063;</a></p>"#)
            .replacingOccurrences(of: #"<input type="checkbox" disabled checked>"#,
                                  with: #"<a href="topreader-preview://task">☑&nbsp;</a>"#)
            .replacingOccurrences(of: #"<input type="checkbox" disabled>"#,
                                  with: #"<a href="topreader-preview://task">☐&nbsp;</a>"#)

        let imported = try NSMutableAttributedString(data: Data(prepared.utf8), options: [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: String.Encoding.utf8.rawValue
        ], documentAttributes: nil)
        imported.beginEditing()
        imported.addAttribute(.foregroundColor, value: NSColor.labelColor,
                              range: NSRange(location: 0, length: imported.length))
        Self.styleParagraphs(in: imported)
        Self.formatMarkers(in: imported)
        anchors = Self.extractAnchors(from: imported)
        imported.endEditing()
        content = imported
    }

    private static func extractAnchors(from content: NSMutableAttributedString) -> [String: Int] {
        var offsets: [String: Int] = [:]
        var markers: [NSRange] = []
        content.enumerateAttribute(.link, in: NSRange(location: 0, length: content.length)) { link, range, _ in
            guard let url = link as? URL, url.scheme == Self.anchorScheme, url.host == "heading",
                  let id = url.pathComponents.last else { return }
            offsets[id] = range.location - markers.count
            markers.append(range)
        }
        for marker in markers.reversed() { content.deleteCharacters(in: marker) }
        return offsets
    }

    private static func formatMarkers(in content: NSMutableAttributedString) {
        let range = NSRange(location: 0, length: content.length)
        var markers: [(String, NSRange)] = []
        content.enumerateAttribute(.link, in: range) { link, range, _ in
            guard let url = link as? URL, url.scheme == anchorScheme,
                  let kind = url.host, ["task", "rule", "code"].contains(kind) else { return }
            markers.append((kind, range))
        }
        let text = content.mutableString
        for (kind, range) in markers.reversed() {
            content.removeAttribute(.link, range: range)
            content.removeAttribute(.underlineStyle, range: range)
            let paragraph = text.paragraphRange(for: range)
            if kind == "task" {
                formatTask(in: content, at: range, start: paragraph.location)
                continue
            }

            // Keep enclosing quote blocks when styling code and dividers.
            let original = content.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle
            let style = NSMutableParagraphStyle()
            style.textBlocks = original?.textBlocks ?? []
            if kind == "code" {
                let block = fullWidthBlock()
                block.setWidth(12, type: .absolute, for: .padding)
                block.setWidth(14, type: .absolute, for: .margin, edge: .maxY)
                block.backgroundColor = NSColor(white: 0.5, alpha: 0.09)
                style.minimumLineHeight = 21
                style.textBlocks.append(block)
                content.removeAttribute(.backgroundColor, range: paragraph)
                content.addAttributes([.paragraphStyle: style, .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)],
                                      range: paragraph)
            } else {
                style.textBlocks.append(separator())
                style.paragraphSpacing = 16
                content.addAttributes([.paragraphStyle: style, .font: NSFont.systemFont(ofSize: 2)], range: paragraph)
                content.deleteCharacters(in: range)
            }
        }
    }

    private static func formatTask(in content: NSMutableAttributedString, at range: NSRange, start: Int) {
        let text = content.mutableString
        let checkbox = text.substring(with: NSRange(location: range.location, length: 1))
        let style = content.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle
        let prefix = text.substring(with: NSRange(location: start, length: range.location - start))
        var index = range.location
        // Replace the unordered bullet but keep the importer's tabs and ordered numbers.
        if style?.textLists.last?.isOrdered == false, prefix.first == "\t", prefix.last == "\t", prefix.count > 2 {
            index = start + 1
            let replacement = NSRange(location: index, length: NSMaxRange(range) - index)
            content.replaceCharacters(in: replacement, with: checkbox + "\t")
        }
        let color = checkbox == "☑" ? NSColor.systemBlue : NSColor.secondaryLabelColor
        content.addAttributes([.foregroundColor: color, .font: NSFont.systemFont(ofSize: 18, weight: .medium)],
                              range: NSRange(location: index, length: 1))
    }

    private static func fullWidthBlock() -> NSTextBlock {
        let block = NSTextBlock()
        block.setContentWidth(100, type: .percentage)
        return block
    }

    private static func separator() -> NSTextBlock {
        let block = fullWidthBlock()
        block.setWidth(1, type: .absolute, for: .border, edge: .maxY)
        block.setBorderColor(.separatorColor)
        return block
    }

    private static func styleParagraphs(in content: NSMutableAttributedString) {
        let text = content.string as NSString
        var quotes: [Int: NSTextBlock] = [:]
        var previousTable: NSTextTable?
        var location = 0
        while location < text.length {
            let range = text.paragraphRange(for: NSRange(location: location, length: 0))
            let attributes = content.attributes(at: location, effectiveRange: nil)
            let style = (attributes[.paragraphStyle] as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle
                ?? NSMutableParagraphStyle()
            let cell = style.textBlocks.last as? NSTextTableBlock
            style.minimumLineHeight = 25
            style.paragraphSpacingBefore = previousTable == nil ? 0 : 16
            style.paragraphSpacing = 12
            if let cell {
                styleTableCell(cell, firstCell: cell.table !== previousTable)
                style.minimumLineHeight = 22
                style.paragraphSpacing = 0
                style.paragraphSpacingBefore = 0
            } else if style.headerLevel > 0 {
                style.paragraphSpacingBefore = location == 0 ? 0 : 16
                style.paragraphSpacing = 14
                if style.headerLevel <= 2 {
                    let rule = separator()
                    rule.setWidth(3, type: .absolute, for: .padding, edge: .maxY)
                    style.textBlocks = [rule]
                    style.paragraphSpacing = 18
                }
            } else if let list = style.textLists.last {
                let next = NSMaxRange(range)
                let nextStyle = next < text.length
                    ? content.attribute(.paragraphStyle, at: next, effectiveRange: nil) as? NSParagraphStyle : nil
                style.paragraphSpacing = nextStyle?.textLists.isEmpty == false ? 9 : 16
                if !list.isOrdered {
                    let indent = CGFloat(style.textLists.count) * 30
                    style.headIndent = indent
                    style.tabStops = [NSTextTab(textAlignment: .center, location: indent - 15),
                                      NSTextTab(textAlignment: .left, location: indent)]
                }
            }
            if let intent = attributes[.presentationIntentAttributeName] as? PresentationIntent {
                for part in intent.components where part.kind == .blockQuote {
                    if quotes[part.identity] == nil {
                        let quote = fullWidthBlock()
                        quote.setWidth(4, type: .absolute, for: .border, edge: .minX)
                        quote.setWidth(14, type: .absolute, for: .padding, edge: .minX)
                        quote.setBorderColor(.quaternaryLabelColor)
                        quotes[part.identity] = quote
                    }
                    if let quote = quotes[part.identity] {
                        style.textBlocks.insert(quote, at: 0)
                    }
                }
            }
            content.addAttribute(.paragraphStyle, value: style, range: range)
            previousTable = cell?.table
            location = NSMaxRange(range)
        }
    }

    private static func styleTableCell(_ cell: NSTextTableBlock, firstCell: Bool) {
        let table = cell.table
        guard table.numberOfColumns > 0 else { return }
        if firstCell {
            table.collapsesBorders = true
            table.setContentWidth(100, type: .percentage)
            // TextKit deducts the imported top margin from the available table width.
            table.setWidth(0, type: .absolute, for: .margin)
        }
        cell.setContentWidth(100 / CGFloat(table.numberOfColumns), type: .percentage)
        cell.setWidth(0, type: .absolute, for: .margin)
        cell.setWidth(7, type: .absolute, for: .padding)
        cell.setWidth(12, type: .absolute, for: .padding, edge: .minX)
        cell.setWidth(12, type: .absolute, for: .padding, edge: .maxX)
        cell.setWidth(1, type: .absolute, for: .border)
        cell.setBorderColor(.separatorColor)
        if cell.startingRow.isMultiple(of: 2) {
            cell.backgroundColor = NSColor(white: 0.5, alpha: 0.07)
        }
    }
}
