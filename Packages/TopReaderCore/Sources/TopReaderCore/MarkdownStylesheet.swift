enum MarkdownStylesheet {
    static let css = """
    :root { color-scheme: light dark; font: 16px/1.6 -apple-system, sans-serif; }
    body { margin: 0 auto; padding: 18px 24px 40px; max-width: 860px; overflow-wrap: anywhere; }
    h1, h2, h3, h4, h5, h6 { line-height: 1.24; margin: 1.1em 0 .45em; }
    body > :first-child { margin-top: 0; }
    p, ul, ol, blockquote, pre, table { margin: .65em 0 1em; }
    ul, ol { padding-left: 1.8em; }
    li > p { margin: .2em 0; }
    a { color: LinkText; }
    blockquote { padding-left: 1em; border-left: 3px solid #7f7f7f66; margin-left: 0; }
    code, kbd { font-family: ui-monospace, monospace; background: #7f7f7f20; border-radius: 4px; padding: .12em .25em; }
    pre { background: #7f7f7f18; padding: 12px; border-radius: 6px; overflow: auto; }
    pre code { background: none; padding: 0; overflow-wrap: normal; }
    table { border-collapse: collapse; display: block; overflow-x: auto; }
    th, td { text-align: left; padding: .35em .65em; border: 1px solid #7f7f7f55; }
    th { background: #7f7f7f18; }
    hr { border: 0; border-top: 1px solid #7f7f7f55; }
    img { max-width: 100%; height: auto; }
    .image-placeholder { opacity: .75; font-style: italic; }
    .task { list-style: none; }
    .task input { margin-left: -1.25em; margin-right: .35em; }
    @media (prefers-color-scheme: dark) { blockquote { border-left-color: #aaa8; } }
    """
}
