import Testing
import TopReaderCore

struct MarkdownHTMLRendererTests {
    @Test func rendersCommonBlocks() {
        let html = MarkdownHTMLRenderer.render("""
        # Setup
        # Setup

        - [x] Done
        - Item

        | Left | Right |
        | :--- | ---: |
        | A | B |

        ```swift
        let b = a < 2
        ```

        [Jump](#setup)
        """)
        #expect(html.contains("<h1 id=\"setup\">Setup</h1>"))
        #expect(html.contains("<h1 id=\"setup-1\">Setup</h1>"))
        #expect(html.contains("disabled checked"))
        #expect(html.contains("<td style=\"text-align:right\">B</td>"))
        #expect(html.contains("let b = a &lt; 2"))
        #expect(html.contains("href=\"#setup\""))
    }

    @Test func rendersOfflineWithOnlyAllowedTagsAndURLs() {
        let html = MarkdownHTMLRenderer.render("""
        Line <br> <kbd onclick="run()">K</kbd>.

        <details><summary>Details</summary>Body</details>

        <script>alert('x')</script>

        ![Embedded](data:image/png;base64,AAAA)
        ![Remote](https://example.com/a.png)
        ![Local](./a.png)
        ![](https://example.com/empty.png)
        [Invalid](javascript:alert%281%29) [Site](https://example.com)
        """)
        #expect(html.contains("Content-Security-Policy"))
        #expect(html.contains("<br> <kbd>K</kbd>"))
        #expect(html.contains("<details><summary>Details</summary>Body</details>"))
        #expect(!html.contains("<script>"))
        #expect(!html.contains("onclick"))
        #expect(!html.contains("src=\"https:"))
        #expect(!html.contains("href=\"javascript:"))
        #expect(html.contains("src=\"data:image/png;base64,AAAA\""))
        #expect(html.contains(">图片无法离线显示（Remote）</span>"))
        #expect(html.contains(">图片无法离线显示（Local）</span>"))
        #expect(html.contains(">图片无法离线显示</span>"))
        #expect(html.contains("href=\"https://example.com\""))
    }
}
