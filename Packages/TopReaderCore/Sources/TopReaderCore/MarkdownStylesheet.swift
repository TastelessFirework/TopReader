enum MarkdownStylesheet {
    static let css = """
    :root { color-scheme: light dark; }
    body { font: 16px/1.6 -apple-system, sans-serif; margin: 0 auto; padding: 36px 4.5%; max-width: 800px; overflow-wrap: anywhere; }
    h1, h2, h3, h4, h5, h6 { line-height: 1.25; margin: 1.2em 0 .5em; font-weight: 650; }
    h1 { font-size: 2.2em; }
    h2 { font-size: 1.75em; }
    h3 { font-size: 1.4em; }
    h4 { font-size: 1.2em; }
    h5 { font-size: 1.05em; }
    h6 { font-size: 1em; }
    h1, h2 { border-bottom: 1px solid #80808033; padding-bottom: .1em; }
    body > :first-child { margin-top: 0; }
    p, ul, ol, blockquote, pre, table { margin: .65em 0 .9em; }
    ul, ol { padding-left: 1.8em; }
    li { margin-bottom: 7px; }
    li > p { margin: 0 0 7px; }
    a { color: LinkText; }
    blockquote { padding-left: 1em; border-left: 3px solid #7f7f7f66; margin-left: 0; }
    code, kbd { font: .88em ui-monospace, monospace; background: #7f7f7f20; border-radius: 4px; padding: .12em .25em; }
    pre { background: #7f7f7f18; padding: 12px; border-radius: 6px; overflow: auto; }
    pre code { background: none; padding: 0; overflow-wrap: normal; }
    table { width: 100%; border-collapse: collapse; }
    th, td { text-align: left; padding: .45em .8em; border: 1px solid #8080804d; }
    th, tbody tr:nth-child(even) td { background: #80808010; }
    hr { border: 0; border-top: 1px solid #7f7f7f55; }
    img { max-width: 100%; height: auto; }
    .image-placeholder { opacity: .75; font-style: italic; }
    .task { list-style: none; }
    .task input { margin-left: -1.25em; margin-right: .35em; }
    @media (prefers-color-scheme: dark) { blockquote { border-left-color: #aaa8; } }
    """
}
