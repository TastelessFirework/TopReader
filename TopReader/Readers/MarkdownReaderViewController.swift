import AppKit
import TopReaderCore

final class MarkdownReaderViewController: NSViewController, DocumentReaderViewController, NSTextViewDelegate {
    private var source: String
    private var html: String
    private var anchors: [String: Int] = [:]
    private var sourceReader: TextReaderViewController?
    private let renderedReader = TextReaderViewController(text: "")
    private var failureView: NSView?

    private(set) var isShowingSource = false
    var onModeChanged: ((Bool) -> Void)?
    var preferredResponder: NSView? { isShowingSource ? sourceReader?.textView : renderedReader.textView }
    var supportsFind: Bool { isShowingSource }

    init(source: String, html: String) {
        self.source = source
        self.html = html
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        view = NSView()
        addChild(renderedReader)
        install(renderedReader.view)
        renderedReader.textView.isRichText = true
        renderedReader.textView.isAutomaticLinkDetectionEnabled = false
        renderedReader.textView.delegate = self
        renderedReader.textView.textContainerInset = CGSize(width: 16, height: 14)
        renderedReader.scroll.allowsMagnification = true
        renderedReader.scroll.minMagnification = 0.6
        renderedReader.scroll.maxMagnification = 2.5
        render()
    }

    func toggleMode() {
        _ = view
        isShowingSource.toggle()
        if isShowingSource { _ = makeSourceReader() }
        updateVisibility()
        onModeChanged?(isShowingSource)
    }

    private func updateVisibility() {
        renderedReader.view.isHidden = isShowingSource || failureView != nil
        sourceReader?.view.isHidden = !isShowingSource
        failureView?.isHidden = isShowingSource
    }

    private func makeSourceReader() -> TextReaderViewController {
        if let sourceReader { return sourceReader }
        let reader = TextReaderViewController(text: source)
        addChild(reader)
        sourceReader = reader
        install(reader.view)
        return reader
    }

    private func install(_ child: NSView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(child)
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: view.topAnchor),
            child.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    func zoomIn() {
        if isShowingSource { sourceReader?.zoomIn() } else { scalePreview(by: 1.15) }
    }

    func zoomOut() {
        if isShowingSource { sourceReader?.zoomOut() } else { scalePreview(by: 1 / 1.15) }
    }

    func resetZoom() {
        if isShowingSource { sourceReader?.resetZoom() } else { resizePreview(to: 1) }
    }

    private func scalePreview(by factor: CGFloat) {
        resizePreview(to: renderedReader.scroll.magnification * factor)
    }

    private func resizePreview(to scale: CGFloat) {
        let scroll = renderedReader.scroll
        let visible = scroll.contentView.bounds
        let bounded = min(max(scale, scroll.minMagnification), scroll.maxMagnification)
        scroll.setMagnification(bounded, centeredAt: CGPoint(x: visible.midX, y: visible.midY))
    }

    func captureViewportState() -> ReaderViewportState {
        let scroll = renderedReader.scroll
        let preview = TextViewportState(zoom: scroll.magnification, position: .init(in: scroll))
        return .markdown(rendered: !isShowingSource, preview: preview, source: sourceReader?.viewport())
    }

    func applyReloadedContent(_ content: LoadedDocumentContent, restoring state: ReaderViewportState) {
        guard case let .markdown(newSource, newHTML) = content,
              case let .markdown(wasRendered, preview, sourceState) = state else { return }
        source = newSource
        html = newHTML
        if let sourceReader, let sourceState {
            sourceReader.replaceText(newSource, restoring: sourceState)
        }
        if wasRendered == isShowingSource { toggleMode() }
        render(restoring: preview)
    }

    private func render(restoring state: TextViewportState? = nil) {
        do {
            let preview = try NativeMarkdownPreview(html: html)
            anchors = preview.anchors
            renderedReader.textView.textStorage?.setAttributedString(preview.content)
            failureView?.removeFromSuperview()
            failureView = nil
            updateVisibility()
            if let state {
                resizePreview(to: state.zoom)
                renderedReader.restore(state.position)
            }
        } catch {
            showRenderFailure()
        }
    }

    private func showRenderFailure() {
        guard failureView == nil else { return }
        let label = NSTextField(labelWithString: "无法渲染 Markdown")
        let retry = NSButton(title: "重试", target: self, action: #selector(retryRendering))
        let source = NSButton(title: "查看源文", target: self, action: #selector(showSource))
        let actions = NSStackView(views: [retry, source])
        let stack = NSStackView(views: [label, actions])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        let backdrop = NSView()
        backdrop.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: backdrop.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: backdrop.centerYAnchor)
        ])
        failureView = backdrop
        install(backdrop)
        updateVisibility()
    }

    @objc private func retryRendering() { render() }

    @objc private func showSource() {
        if !isShowingSource { toggleMode() }
    }

    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        let url = (link as? URL) ?? (link as? String).flatMap { URL(string: $0) }
        guard let url else { return true }
        if url.scheme == NativeMarkdownPreview.anchorScheme, url.host == "jump" {
            if let fragment = URLComponents(url: url, resolvingAgainstBaseURL: false)?.fragment,
               let offset = anchors[fragment] {
                textView.scrollRangeToVisible(NSRange(location: offset, length: 0))
            }
        } else if let external = MarkdownHTMLRenderer.externalURL(url) {
            NSWorkspace.shared.open(external)
        }
        return true
    }
}

@MainActor
private struct NativeMarkdownPreview {
    static let anchorScheme = "topreader-preview"
    let content: NSAttributedString
    let anchors: [String: Int]

    init(html: String) throws {
        // The Core renderer supplies sanitized, self-contained HTML. Absolute internal links
        // preserve heading locations and fragment links through AppKit's attributed-text import.
        let prepared = html
            .replacingOccurrences(of: #"(<h[1-6] id="([^"]+)">)"#,
                                  with: #"$1<a href="topreader-preview://heading/$2">&#x2063;</a>"#,
                                  options: .regularExpression)
            .replacingOccurrences(of: ##"href="#([^"]*)""##,
                                  with: ##"href="topreader-preview://jump/#$1""##,
                                  options: .regularExpression)
            .replacingOccurrences(of: "<details>", with: "<details open>")
            .replacingOccurrences(of: #"<input type="checkbox" disabled checked>"#, with: "☑ ")
            .replacingOccurrences(of: #"<input type="checkbox" disabled>"#, with: "☐ ")

        let imported = try NSMutableAttributedString(data: Data(prepared.utf8), options: [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: String.Encoding.utf8.rawValue
        ], documentAttributes: nil)
        let range = NSRange(location: 0, length: imported.length)
        var offsets: [String: Int] = [:]
        var markers: [NSRange] = []
        imported.enumerateAttribute(.link, in: range) { link, range, _ in
            guard let url = link as? URL, url.scheme == Self.anchorScheme, url.host == "heading",
                  let id = url.pathComponents.last else { return }
            offsets[id] = range.location - markers.count
            markers.append(range)
        }
        imported.addAttribute(.foregroundColor, value: NSColor.labelColor, range: range)
        for marker in markers.reversed() { imported.deleteCharacters(in: marker) }
        anchors = offsets
        content = imported
    }
}
