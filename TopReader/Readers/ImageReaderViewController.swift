import AppKit

final class ImageReaderViewController: NSViewController, DocumentReaderViewController {
    private let scroll = ImageScrollView()
    private let canvas: ImageCanvas
    private var fitsWindow = true
    private var lastViewportSize: CGSize = .zero

    init(image: CGImage) {
        canvas = ImageCanvas(image: image)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        scroll.contentView = CenteringClipView()
        scroll.documentView = canvas
        scroll.allowsMagnification = true
        scroll.minMagnification = 0.1
        scroll.maxMagnification = 16
        scroll.hasHorizontalScroller = true
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.backgroundColor = .windowBackgroundColor
        scroll.gestureStarted = { [weak self] in self?.fitsWindow = false }
        canvas.scrollView = scroll
        canvas.doubleClick = { [weak self] in self?.toggleActualSize() }
        view = scroll
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let size = scroll.contentView.frame.size
        guard size != lastViewportSize else { return }
        lastViewportSize = size
        updateFitLimit()
        if fitsWindow { fit() }
    }

    func zoomIn() { zoom(by: 1.20) }
    func zoomOut() { zoom(by: 1 / 1.20) }

    func resetZoom() {
        _ = view
        fitsWindow = true
        fit()
    }

    func captureViewportState() -> ReaderViewportState {
        _ = view
        return .image(zoom: scroll.magnification, fits: fitsWindow, position: .init(in: scroll))
    }

    func applyReloadedContent(_ content: LoadedDocumentContent, restoring state: ReaderViewportState) {
        guard case let .image(image) = content,
              case let .image(zoom, fits, position) = state else { return }
        _ = view
        canvas.replaceImage(image)
        updateFitLimit()
        fitsWindow = fits
        if fits { fit() } else { setMagnification(zoom) }
        position.restore(in: scroll)
    }

    private var fitMagnification: CGFloat? {
        let viewport = scroll.contentView.frame.size
        guard viewport.width > 0, viewport.height > 0 else { return nil }
        let size = canvas.frame.size
        return min(1, viewport.width / size.width, viewport.height / size.height)
    }

    private func updateFitLimit() {
        scroll.minMagnification = min(0.1, fitMagnification ?? 0.1)
    }

    private func fit() {
        if let magnification = fitMagnification { setMagnification(magnification) }
    }

    private func zoom(by multiplier: CGFloat) {
        _ = view
        fitsWindow = false
        setMagnification(scroll.magnification * multiplier)
    }

    private func setMagnification(_ value: CGFloat) {
        let center = CGPoint(x: scroll.contentView.bounds.midX, y: scroll.contentView.bounds.midY)
        let magnitude = min(max(value, scroll.minMagnification), scroll.maxMagnification)
        scroll.setMagnification(magnitude, centeredAt: center)
    }

    private func toggleActualSize() {
        if fitsWindow {
            fitsWindow = false
            setMagnification(1)
        } else {
            resetZoom()
        }
    }
}

private final class ImageScrollView: NSScrollView {
    var gestureStarted: (() -> Void)?

    override func magnify(with event: NSEvent) {
        gestureStarted?()
        super.magnify(with: event)
    }
}

private final class CenteringClipView: NSClipView {
    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var bounds = super.constrainBoundsRect(proposedBounds)
        guard let document = documentView?.frame else { return bounds }
        if bounds.width > document.width { bounds.origin.x = document.midX - bounds.width / 2 }
        if bounds.height > document.height { bounds.origin.y = document.midY - bounds.height / 2 }
        return bounds
    }
}

private final class ImageCanvas: NSView {
    weak var scrollView: NSScrollView?
    var doubleClick: (() -> Void)?
    private var image: CGImage
    private var dragOrigin: CGPoint?
    private var dragViewport: CGPoint?

    init(image: CGImage) {
        self.image = image
        super.init(frame: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }

    required init?(coder: NSCoder) { nil }

    func replaceImage(_ image: CGImage) {
        self.image = image
        setFrameSize(CGSize(width: image.width, height: image.height))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        switch image.alphaInfo {
        case .premultipliedLast, .premultipliedFirst, .last, .first, .alphaOnly:
            drawCheckerboard(in: context, dirtyRect: dirtyRect)
        default: break
        }
        context.interpolationQuality = .high
        context.draw(image, in: bounds)
    }

    private func drawCheckerboard(in context: CGContext, dirtyRect: CGRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let base = NSColor(white: dark ? 0.22 : 0.88, alpha: 1).cgColor
        let tile = NSColor(white: dark ? 0.29 : 0.96, alpha: 1).cgColor
        let clipped = dirtyRect.intersection(visibleRect).intersection(bounds)
        let side = 12 / (scrollView?.magnification ?? 1)
        guard !clipped.isNull else { return }
        context.setFillColor(base)
        context.fill(clipped)
        context.setFillColor(tile)
        let startX = Int(floor(clipped.minX / side))
        let startY = Int(floor(clipped.minY / side))
        let endX = Int(ceil(clipped.maxX / side))
        let endY = Int(ceil(clipped.maxY / side))
        for y in startY..<endY {
            for x in startX..<endX where (x + y).isMultiple(of: 2) {
                context.fill(CGRect(x: CGFloat(x) * side, y: CGFloat(y) * side, width: side, height: side))
            }
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            doubleClick?()
            return
        }
        dragOrigin = event.locationInWindow
        dragViewport = scrollView?.contentView.bounds.origin
    }

    override func mouseDragged(with event: NSEvent) {
        guard let scrollView, let start = dragOrigin, let origin = dragViewport else { return }
        let delta = event.locationInWindow
        let scale = scrollView.magnification
        scrollView.contentView.scroll(to: CGPoint(x: origin.x - (delta.x - start.x) / scale,
                                                  y: origin.y - (delta.y - start.y) / scale))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    override func mouseUp(with event: NSEvent) {
        dragOrigin = nil
        dragViewport = nil
    }
}
