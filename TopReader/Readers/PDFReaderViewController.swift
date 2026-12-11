import AppKit
import PDFKit
import TopReaderCore

final class PDFReaderViewController: NSViewController, DocumentReaderViewController, PDFViewDelegate {
    private let pdfView = FileDropPDFView()
    private let number = NSTextField(labelWithString: "")
    private var numberTask: Task<Void, Never>?
    private var document: PDFDocument
    private var fitsWidth = true
    private var layoutWidth: CGFloat = 0
    private let outlinePopover = NSPopover()

    var preferredResponder: NSView? { pdfView }
    var hasOutline: Bool { (document.outlineRoot?.numberOfChildren ?? 0) > 0 }

    init(document: PDFDocument) {
        self.document = document
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        let root = NSView()
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.displayBox = .cropBox
        pdfView.displaysPageBreaks = true
        pdfView.autoScales = true
        pdfView.minScaleFactor = 0.25
        pdfView.maxScaleFactor = 6
        pdfView.delegate = self
        pdfView.enableDataDetectors = false
        pdfView.registerForDraggedTypes([.fileURL])
        pdfView.didPinch = { [weak self] in self?.stopWidthFit() }

        let badge = NSVisualEffectView()
        badge.material = .popover
        badge.blendingMode = .withinWindow
        badge.wantsLayer = true
        badge.layer?.cornerRadius = 6
        badge.alphaValue = 0
        number.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        number.setAccessibilityLabel("PDF 页码")
        for item in [pdfView, badge] {
            item.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(item)
        }
        number.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(number)
        NSLayoutConstraint.activate([
            pdfView.topAnchor.constraint(equalTo: root.topAnchor),
            pdfView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            pdfView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            badge.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -18),
            badge.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12),
            number.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 7),
            number.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -7),
            number.topAnchor.constraint(equalTo: badge.topAnchor, constant: 4),
            number.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -4)
        ])
        view = root
        pdfView.document = document
        NotificationCenter.default.addObserver(self, selector: #selector(pageChanged),
                                               name: .PDFViewPageChanged, object: pdfView)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        if fitsWidth && pdfView.bounds.width != layoutWidth { applyWidthFit() }
    }

    func zoomIn() { changeZoom(by: 1.15) }
    func zoomOut() { changeZoom(by: 1 / 1.15) }

    func resetZoom() {
        _ = view
        fitsWidth = true
        pdfView.autoScales = true
        applyWidthFit()
    }

    private func changeZoom(by multiplier: CGFloat) {
        _ = view
        let target = pdfView.scaleFactor * multiplier
        stopWidthFit()
        pdfView.scaleFactor = clampedZoom(target)
    }

    private func stopWidthFit() {
        fitsWidth = false
        pdfView.autoScales = false
    }

    private func applyWidthFit() {
        layoutWidth = pdfView.bounds.width
        guard let first = document.page(at: 0), layoutWidth > 24 else { return }
        let bounds = first.bounds(for: .cropBox)
        let pageWidth = first.rotation.isMultiple(of: 180) ? bounds.width : bounds.height
        guard pageWidth > 0 else { return }
        pdfView.autoScales = false
        pdfView.scaleFactor = clampedZoom((layoutWidth - 20) / pageWidth)
    }

    private func clampedZoom(_ value: CGFloat) -> CGFloat { min(max(value, 0.25), 6) }

    func captureViewportState() -> ReaderViewportState {
        _ = view
        let page = pdfView.currentPage
        let index = page.map { document.index(for: $0) } ?? 0
        let point: CGPoint
        if let page {
            let visibleTopLeft = CGPoint(x: pdfView.bounds.minX, y: pdfView.bounds.maxY)
            let local = pdfView.convert(visibleTopLeft, to: page)
            let box = page.bounds(for: .cropBox)
            point = CGPoint(x: fraction(local.x - box.minX, span: box.width),
                            y: fraction(local.y - box.minY, span: box.height))
        } else {
            point = CGPoint(x: 0, y: 1)
        }
        return .pdf(page: index, point: point, zoom: pdfView.scaleFactor, fits: fitsWidth)
    }

    func applyReloadedContent(_ content: LoadedDocumentContent, restoring state: ReaderViewportState) {
        guard case let .pdf(newDocument) = content,
              case let .pdf(index, point, scale, fits) = state else { return }
        _ = view
        outlinePopover.close()
        outlinePopover.contentViewController = nil
        document = newDocument
        fitsWidth = fits
        pdfView.document = newDocument
        if fits {
            applyWidthFit()
        } else {
            pdfView.autoScales = false
            pdfView.scaleFactor = clampedZoom(scale)
        }
        pdfView.layoutDocumentView()
        if let page = newDocument.page(at: min(max(index, 0), newDocument.pageCount - 1)) {
            let bounds = page.bounds(for: .cropBox)
            let position = CGPoint(x: bounds.minX + point.x * bounds.width, y: bounds.minY + point.y * bounds.height)
            pdfView.go(to: PDFDestination(page: page, at: position))
        }
    }

    private func fraction(_ offset: CGFloat, span: CGFloat) -> CGFloat {
        span > 0 ? min(max(offset / span, 0), 1) : 0
    }

    @objc private func pageChanged() {
        guard let page = pdfView.currentPage, let badge = number.superview else { return }
        number.stringValue = "\(document.index(for: page) + 1) / \(document.pageCount)"
        badge.animator().alphaValue = 1
        numberTask?.cancel()
        numberTask = Task { [weak badge] in
            do { try await Task.sleep(for: .seconds(1.2)) } catch { return }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                badge?.animator().alphaValue = 0
            }
        }
    }

    nonisolated func pdfViewWillClick(onLink sender: PDFView, with url: URL) {
        guard let allowed = MarkdownHTMLRenderer.externalURL(url) else { return }
        Task { @MainActor in NSWorkspace.shared.open(allowed) }
    }

    func nextPage() { pdfView.goToNextPage(nil) }
    func previousPage() { pdfView.goToPreviousPage(nil) }

    func showOutline(relativeTo anchor: NSView) {
        guard let outline = document.outlineRoot, outline.numberOfChildren > 0 else { return }
        let controller = PDFOutlineController(root: outline) { [weak self] node in
            guard let self else { return }
            if let destination = node.destination {
                pdfView.go(to: destination)
            } else if let action = node.action {
                pdfView.perform(action)
            }
            outlinePopover.close()
        }
        outlinePopover.contentViewController = controller
        outlinePopover.behavior = .transient
        outlinePopover.contentSize = CGSize(width: 260, height: 260)
        outlinePopover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
    }
}

private final class FileDropPDFView: PDFView {
    var didPinch: (() -> Void)?

    override func perform(_ action: PDFAction) {
        if let link = action as? PDFActionURL, let url = link.url {
            delegate?.pdfViewWillClick?(onLink: self, with: url)
        } else if action is PDFActionGoTo {
            super.perform(action)
        } else if let named = action as? PDFActionNamed {
            switch named.name {
            case .firstPage, .lastPage, .nextPage, .previousPage, .goBack, .goForward: super.perform(named)
            default: break
            }
        }
    }

    override func magnify(with event: NSEvent) {
        didPinch?()
        super.magnify(with: event)
    }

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

private final class PDFOutlineController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {
    private let root: PDFOutline
    private let select: (PDFOutline) -> Void
    private let outlineView = NSOutlineView()

    init(root: PDFOutline, select: @escaping (PDFOutline) -> Void) {
        self.root = root
        self.select = select
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.documentView = outlineView
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("title"))
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column
        outlineView.headerView = nil
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.reloadData()
        view = scroll
    }

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        ((item as? PDFOutline) ?? root).numberOfChildren
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        ((item as? PDFOutline) ?? root).child(at: index) ?? root
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        ((item as? PDFOutline)?.numberOfChildren ?? 0) > 0
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        let label = NSTextField(labelWithString: (item as? PDFOutline)?.label ?? "")
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        let row = outlineView.selectedRow
        guard row >= 0, let node = outlineView.item(atRow: row) as? PDFOutline else { return }
        if node.destination != nil || node.action != nil {
            select(node)
        } else {
            outlineView.expandItem(node)
        }
    }
}
