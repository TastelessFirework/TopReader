import AppKit

final class TextReaderViewController: NSViewController, DocumentReaderViewController {
    let textView = FileDropTextView()
    let scroll = NSScrollView()
    private var text: String
    private var zoom: CGFloat = 1

    var preferredResponder: NSView? { textView }
    var supportsFind: Bool { true }

    init(text: String) {
        self.text = text
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.backgroundColor = .textBackgroundColor
        scroll.documentView = textView

        textView.minSize = CGSize(width: 0, height: 0)
        textView.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainerInset = CGSize(width: 10, height: 10)
        textView.isEditable = false
        textView.isRichText = false
        textView.isSelectable = true
        textView.usesFindBar = true
        textView.backgroundColor = .textBackgroundColor
        textView.textColor = .textColor
        textView.registerForDraggedTypes([.fileURL])
        textView.string = text
        textView.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        view = scroll
    }

    func zoomIn() { setZoom(zoom * 1.15) }
    func zoomOut() { setZoom(zoom / 1.15) }
    func resetZoom() { setZoom(1) }

    func captureViewportState() -> ReaderViewportState {
        let state = viewport()
        return .text(zoom: state.zoom, position: state.position)
    }

    func viewport() -> TextViewportState {
        _ = view
        return TextViewportState(zoom: zoom, position: .init(in: scroll))
    }

    func applyReloadedContent(_ content: LoadedDocumentContent, restoring state: ReaderViewportState) {
        guard case let .text(text) = content, case let .text(zoom, position) = state else { return }
        replaceText(text, restoring: TextViewportState(zoom: zoom, position: position))
    }

    func replaceText(_ text: String, restoring state: TextViewportState) {
        _ = view
        self.text = text
        textView.string = text
        applyZoom(state.zoom)
        restore(state.position)
    }

    private func setZoom(_ value: CGFloat) {
        let position = viewport().position
        applyZoom(value)
        restore(position)
    }

    private func applyZoom(_ value: CGFloat) {
        zoom = min(max(value, 0.7), 2.5)
        textView.font = .monospacedSystemFont(ofSize: 14 * zoom, weight: .regular)
    }

    func restore(_ position: ReaderViewportState.ScrollPosition) {
        view.layoutSubtreeIfNeeded()
        if let container = textView.textContainer, let layout = textView.layoutManager {
            layout.ensureLayout(for: container)
            let used = layout.usedRect(for: container)
            textView.frame.size.height = max(scroll.contentSize.height, used.height + textView.textContainerInset.height * 2)
        }
        position.restore(in: scroll)
    }
}

final class FileDropTextView: NSTextView {
    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        (window as? FloatingPanel)?.draggingEntered(sender) ?? []
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        (window as? FloatingPanel)?.draggingUpdated(sender) ?? []
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        (window as? FloatingPanel)?.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        (window as? FloatingPanel)?.prepareForDragOperation(sender) ?? false
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        (window as? FloatingPanel)?.performDragOperation(sender) ?? false
    }
}
