import AppKit

enum ReaderViewportState {
    struct ScrollPosition {
        var horizontal: CGFloat = 0
        var vertical: CGFloat = 0

        @MainActor
        init(in scrollView: NSScrollView) {
            let visible = scrollView.contentView.bounds
            let document = scrollView.documentView?.frame.size ?? .zero
            horizontal = Self.fraction(offset: visible.minX, span: document.width - visible.width)
            vertical = Self.fraction(offset: visible.minY, span: document.height - visible.height)
        }

        @MainActor
        func restore(in scrollView: NSScrollView) {
            let clip = scrollView.contentView
            let size = scrollView.documentView?.frame.size ?? clip.bounds.size
            clip.scroll(to: CGPoint(
                x: horizontal * max(0, size.width - clip.bounds.width),
                y: vertical * max(0, size.height - clip.bounds.height)
            ))
            scrollView.reflectScrolledClipView(clip)
        }

        private static func fraction(offset: CGFloat, span: CGFloat) -> CGFloat {
            span > 0 ? min(max(offset / span, 0), 1) : 0
        }
    }

    case image(zoom: CGFloat, fits: Bool, position: ScrollPosition)
    case pdf(page: Int, point: CGPoint, zoom: CGFloat, fits: Bool)
    case text(zoom: CGFloat, position: ScrollPosition)
    case markdown(rendered: Bool, preview: TextViewportState, source: TextViewportState?)
}

struct TextViewportState {
    let zoom: CGFloat
    let position: ReaderViewportState.ScrollPosition
}

@MainActor
protocol DocumentReaderViewController: NSViewController {
    var preferredResponder: NSView? { get }
    var supportsFind: Bool { get }

    func zoomIn()
    func zoomOut()
    func resetZoom()
    func captureViewportState() -> ReaderViewportState
    func applyReloadedContent(_ content: LoadedDocumentContent, restoring state: ReaderViewportState)
}

extension DocumentReaderViewController {
    var preferredResponder: NSView? { view }
    var supportsFind: Bool { false }
}
