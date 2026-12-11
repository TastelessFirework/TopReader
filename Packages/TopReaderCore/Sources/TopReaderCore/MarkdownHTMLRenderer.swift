import Foundation
import Markdown

public enum MarkdownHTMLRenderer {
    public static func render(_ source: String) -> String {
        var renderer = HTMLRenderer()
        let body = renderer.children(of: Document(parsing: source))
        return """
        <!doctype html>
        <html lang="zh-Hans">
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src data:;">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>\(MarkdownStylesheet.css)</style>
        </head>
        <body>\(body)</body>
        </html>
        """
    }

    public static func externalURL(_ url: URL) -> URL? {
        switch url.scheme?.lowercased() {
        case "http", "https": return url.host?.isEmpty == false ? url : nil
        case "mailto": return url.resourceSpecifierAfterScheme.isEmpty ? nil : url
        default: return nil
        }
    }
}

private extension URL {
    var resourceSpecifierAfterScheme: Substring {
        absoluteString.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).last ?? ""
    }
}

private struct HTMLRenderer {
    private var headingIDs: Set<String> = []

    mutating func children(of markup: any Markup) -> String {
        markup.children.map { render($0) }.joined()
    }

    private mutating func render(_ markup: any Markup) -> String {
        switch markup {
        case let node as Text: return escape(node.string)
        case let node as Heading:
            let id = headingID(node.plainText)
            return "<h\(node.level) id=\"\(escape(id))\">\(children(of: node))</h\(node.level)>"
        case is Paragraph: return "<p>\(children(of: markup))</p>"
        case is Emphasis: return "<em>\(children(of: markup))</em>"
        case is Strong: return "<strong>\(children(of: markup))</strong>"
        case is Strikethrough: return "<del>\(children(of: markup))</del>"
        case is BlockQuote: return "<blockquote>\(children(of: markup))</blockquote>"
        case is UnorderedList: return "<ul>\(children(of: markup))</ul>"
        case let node as OrderedList:
            let start = node.startIndex == 1 ? "" : " start=\"\(node.startIndex)\""
            return "<ol\(start)>\(children(of: node))</ol>"
        case let node as ListItem:
            let body = children(of: node)
            guard let checkbox = node.checkbox else { return "<li>\(body)</li>" }
            let checked = checkbox == .checked ? " checked" : ""
            return "<li class=\"task\"><input type=\"checkbox\" disabled\(checked)>\(body)</li>"
        case is ThematicBreak: return "<hr>"
        case is LineBreak: return "<br>"
        case is SoftBreak: return "\n"
        case let node as InlineCode: return "<code>\(escape(node.code))</code>"
        case let node as CodeBlock:
            let language = node.language.map { " class=\"language-\(escape($0))\"" } ?? ""
            return "<pre><code\(language)>\(escape(node.code))</code></pre>"
        case let node as InlineHTML: return sanitizedHTML(node.rawHTML)
        case let node as HTMLBlock: return sanitizedHTML(node.rawHTML)
        case let node as Link:
            let label = children(of: node)
            guard let destination = node.destination, allowsLink(destination) else { return label }
            return "<a href=\"\(escape(destination))\">\(label)</a>"
        case let node as Image: return image(node)
        case let node as Table: return table(node)
        default: return children(of: markup)
        }
    }

    private mutating func headingID(_ title: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.nonBaseCharacters).union(CharacterSet(charactersIn: "-_"))
        let slug = title.lowercased().unicodeScalars.compactMap { scalar -> String? in
            if allowed.contains(scalar) { return String(scalar) }
            if CharacterSet.whitespacesAndNewlines.contains(scalar) { return "-" }
            return nil
        }.joined().split(separator: "-").joined(separator: "-")
        let base = slug.isEmpty ? "section" : slug
        var id = base
        var suffix = 1
        while !headingIDs.insert(id).inserted {
            id = "\(base)-\(suffix)"
            suffix += 1
        }
        return id
    }

    private mutating func table(_ node: Table) -> String {
        let alignment = node.columnAlignments
        let head = row(node.head, tag: "th", alignment: alignment)
        let body = node.body.children.map { row($0, tag: "td", alignment: alignment) }.joined()
        return "<table><thead>\(head)</thead><tbody>\(body)</tbody></table>"
    }

    private mutating func row(_ node: any Markup, tag: String, alignment: [Table.ColumnAlignment?]) -> String {
        let content = node.children.enumerated().map { index, cell in
            let css: String
            switch index < alignment.count ? alignment[index] : nil {
            case .left: css = " style=\"text-align:left\""
            case .right: css = " style=\"text-align:right\""
            case .center: css = " style=\"text-align:center\""
            case nil: css = ""
            }
            return "<\(tag)\(css)>\(children(of: cell))</\(tag)>"
        }.joined()
        return "<tr>\(content)</tr>"
    }

    private func image(_ image: Image) -> String {
        let alt = image.plainText
        if let source = image.source, isEmbeddedImage(source) {
            return "<img src=\"\(escape(source))\" alt=\"\(escape(alt))\">"
        }
        let label = alt.isEmpty ? "图片无法离线显示" : alt
        return "<span class=\"image-placeholder\" title=\"图片无法离线显示\">\(escape(label))</span>"
    }

    private func isEmbeddedImage(_ source: String) -> Bool {
        guard let comma = source.firstIndex(of: ","), comma < source.index(before: source.endIndex) else { return false }
        let metadata = source[..<comma]
        return metadata.range(
            of: #"^data:image/[a-z0-9.+-]+(?:;charset=[a-z0-9.-]+)?(?:;base64)?$"#,
            options: [.caseInsensitive, .regularExpression]
        ) != nil
    }

    private func allowsLink(_ destination: String) -> Bool {
        if destination.hasPrefix("#") { return true }
        guard let url = URL(string: destination) else { return false }
        return MarkdownHTMLRenderer.externalURL(url) != nil
    }

    private func sanitizedHTML(_ html: String) -> String {
        // Reconstruct only these tags; the original tag attributes never enter the page.
        let pattern = #"<(/?)(br|kbd|details|summary|sup|sub|u|mark)(?=[\s/>])(?:[^<>"']|"[^"]*"|'[^']*')*>"#
        guard let expression = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return escape(html)
        }
        var result = ""
        var cursor = html.startIndex
        for match in expression.matches(in: html, range: NSRange(html.startIndex..., in: html)) {
            guard let range = Range(match.range, in: html),
                  let slash = Range(match.range(at: 1), in: html),
                  let name = Range(match.range(at: 2), in: html) else { continue }
            result += escape(String(html[cursor..<range.lowerBound]))
            result += "<\(html[slash])\(html[name].lowercased())>"
            cursor = range.upperBound
        }
        result += escape(String(html[cursor...]))
        return result
    }

    private func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
