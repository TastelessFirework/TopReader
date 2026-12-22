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
        scroll.installHoverScrollers()
        scroll.backgroundColor = .windowBackgroundColor
        scroll.gestureStarted = { [weak self] in self?.fitsWindow = false }
        scroll.wheelZoom = { [weak self] multiplier, point in
            self?.zoom(by: multiplier, centeredAt: point)
        }
        canvas.scrollView = scroll
        canvas.doubleClick = { [weak self] in self?.toggleActualSize() }
        view = scroll
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        scroll.restoreLiveResizePosition()
        let size = scroll.contentView.frame.size
        guard size.width > 0, size.height > 0, size != lastViewportSize else { return }
        let previousSize = lastViewportSize
        lastViewportSize = size
        updateFitLimit()
        if previousSize == .zero {
            fit()
        } else if let viewportMagnification,
                  size.width > previousSize.width || size.height > previousSize.height,
                  min(viewportMagnification, scroll.maxMagnification) > scroll.magnification + 0.000001 {
            // Both image dimensions now fit with room to spare.
            centerImage(at: viewportMagnification)
            fitsWindow = viewportMagnification <= 1
        } else {
            // Resizing never reduces the current scale.
            if let fitMagnification, abs(scroll.magnification - fitMagnification) > 0.000001 {
                fitsWindow = false
            }
        }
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

    private var viewportMagnification: CGFloat? {
        let viewport = scroll.contentView.frame.size
        guard viewport.width > 0, viewport.height > 0 else { return nil }
        let size = canvas.frame.size
        return min(viewport.width / size.width, viewport.height / size.height)
    }

    private var fitMagnification: CGFloat? {
        viewportMagnification.map { min(1, $0) }
    }

    private func updateFitLimit() {
        scroll.minMagnification = min(0.1, fitMagnification ?? 0.1, scroll.magnification)
    }

    private func fit() {
        if let magnification = fitMagnification { centerImage(at: magnification) }
    }

    private func zoom(by multiplier: CGFloat, centeredAt point: CGPoint? = nil) {
        _ = view
        fitsWindow = false
        setMagnification(scroll.magnification * multiplier, centeredAt: point)
    }

    private func setMagnification(_ value: CGFloat, centeredAt point: CGPoint? = nil) {
        let clip = scroll.contentView
        let center = point ?? CGPoint(x: clip.bounds.midX, y: clip.bounds.midY)
        let magnitude = min(max(value, scroll.minMagnification), scroll.maxMagnification)
        guard magnitude != scroll.magnification else { return }
        (clip as? CenteringClipView)?.clearResizePadding()
        scroll.setMagnification(magnitude, centeredAt: center)
        scroll.updateLiveResizeAnchor()
    }

    private func centerImage(at magnitude: CGFloat) {
        setMagnification(magnitude)
        let clip = scroll.contentView
        (clip as? CenteringClipView)?.clearResizePadding()
        let origin = CGPoint(x: canvas.frame.midX - clip.bounds.width / 2,
                             y: canvas.frame.midY - clip.bounds.height / 2)
        clip.scroll(to: clip.constrainBoundsRect(CGRect(origin: origin, size: clip.bounds.size)).origin)
        scroll.reflectScrolledClipView(clip)
        scroll.updateLiveResizeAnchor()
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
    var wheelZoom: ((CGFloat, CGPoint) -> Void)?
    private var suppressWheelMomentum = false
    private var liveResizeAnchor: CGPoint?
    private let horizontalHoverScroller = ImageHoverScroller(frame: CGRect(x: 0, y: 0, width: 100, height: 15))
    private let verticalHoverScroller = ImageHoverScroller(frame: CGRect(x: 0, y: 0, width: 15, height: 100))
    private var hoverScrollersInstalled = false
    private var mouseIsOver = false

    func installHoverScrollers() {
        // Use native scrollbar controls over the viewport, independently of the
        // system overlay timer, so they stay visible for the entire hover.
        hasHorizontalScroller = false
        hasVerticalScroller = false
        for scroller in [horizontalHoverScroller, verticalHoverScroller] {
            scroller.scrollerStyle = .legacy
            scroller.controlSize = .small
            scroller.isEnabled = true
            scroller.isHidden = true
            scroller.target = self
            scroller.action = #selector(hoverScrollerChanged(_:))
            scroller.trackingEnded = { [weak self] in self?.refreshMouseLocation() }
            addSubview(scroller, positioned: .above, relativeTo: contentView)
        }
        horizontalHoverScroller.setAccessibilityLabel("横向滚动条")
        verticalHoverScroller.setAccessibilityLabel("竖向滚动条")
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .enabledDuringMouseDrag],
                                       owner: self))
        hoverScrollersInstalled = true
        updateHoverScrollers()
    }

    override func mouseEntered(with event: NSEvent) {
        mouseIsOver = true
        updateHoverScrollers()
    }

    override func mouseExited(with event: NSEvent) {
        mouseIsOver = false
        updateHoverScrollers()
    }

    private func refreshMouseLocation() {
        mouseIsOver = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil)) } ?? false
        updateHoverScrollers()
    }

    override func reflectScrolledClipView(_ clipView: NSClipView) {
        super.reflectScrolledClipView(clipView)
        updateHoverScrollers()
    }

    private func updateHoverScrollers() {
        guard hoverScrollersInstalled else { return }
        let clip = contentView
        let viewport = clip.bounds
        let document = clip.documentRect
        let horizontalSpan = max(0, document.width - viewport.width)
        let verticalSpan = max(0, document.height - viewport.height)
        let hovered = mouseIsOver || horizontalHoverScroller.isTrackingMouse || verticalHoverScroller.isTrackingMouse
        let showHorizontal = hovered && horizontalSpan * magnification > 0.5
        let showVertical = hovered && verticalSpan * magnification > 0.5
        let thickness = NSScroller.scrollerWidth(for: .small, scrollerStyle: .legacy)
        let frame = clip.frame

        horizontalHoverScroller.frame = CGRect(x: frame.minX, y: isFlipped ? frame.maxY - thickness : frame.minY,
                                              width: max(0, frame.width - (showVertical ? thickness : 0)), height: thickness)
        verticalHoverScroller.frame = CGRect(x: frame.maxX - thickness, y: isFlipped ? frame.minY : frame.minY + (showHorizontal ? thickness : 0),
                                            width: thickness, height: max(0, frame.height - (showHorizontal ? thickness : 0)))
        horizontalHoverScroller.isHidden = !showHorizontal
        verticalHoverScroller.isHidden = !showVertical

        if showHorizontal {
            horizontalHoverScroller.knobProportion = min(1, viewport.width / document.width)
            horizontalHoverScroller.doubleValue = min(max((viewport.minX - document.minX) / horizontalSpan, 0), 1)
        }
        if showVertical {
            verticalHoverScroller.knobProportion = min(1, viewport.height / document.height)
            let offset = clip.isFlipped ? viewport.minY - document.minY : document.maxY - viewport.maxY
            verticalHoverScroller.doubleValue = min(max(offset / verticalSpan, 0), 1)
        }
    }

    @objc private func hoverScrollerChanged(_ sender: NSScroller) {
        let clip = contentView
        let viewport = clip.bounds
        let document = clip.documentRect
        let horizontal = sender === horizontalHoverScroller
        let length = horizontal ? viewport.width : viewport.height
        let span = (horizontal ? document.width : document.height) - length
        guard span > 0 else { return }
        var fraction = CGFloat(sender.doubleValue)
        if sender.hitPart == .decrementPage { fraction -= length / span }
        if sender.hitPart == .incrementPage { fraction += length / span }
        let offset = min(max(fraction, 0), 1) * span
        var origin = viewport.origin
        if horizontal {
            origin.x = document.minX + offset
        } else {
            origin.y = clip.isFlipped ? document.minY + offset : document.maxY - viewport.height - offset
        }
        clip.scroll(to: clip.constrainBoundsRect(CGRect(origin: origin, size: viewport.size)).origin)
        reflectScrolledClipView(clip)
    }

    override func viewWillStartLiveResize() {
        super.viewWillStartLiveResize()
        guard let window else { return }
        liveResizeAnchor = window.convertPoint(toScreen: contentView.convert(.zero, to: nil))
        let notifications = NotificationCenter.default
        notifications.addObserver(self, selector: #selector(windowGeometryChanged),
                                  name: NSWindow.didResizeNotification, object: window)
        notifications.addObserver(self, selector: #selector(windowGeometryChanged),
                                  name: NSWindow.didMoveNotification, object: window)
    }

    override func viewDidEndLiveResize() {
        super.viewDidEndLiveResize()
        restoreLiveResizePosition()
        liveResizeAnchor = nil
        let notifications = NotificationCenter.default
        notifications.removeObserver(self, name: NSWindow.didResizeNotification, object: window)
        notifications.removeObserver(self, name: NSWindow.didMoveNotification, object: window)
    }

    func updateLiveResizeAnchor() {
        guard liveResizeAnchor != nil, let window else { return }
        liveResizeAnchor = window.convertPoint(toScreen: contentView.convert(.zero, to: nil))
    }

    @objc private func windowGeometryChanged(_ notification: Notification) {
        restoreLiveResizePosition()
    }

    func restoreLiveResizePosition() {
        guard let anchor = liveResizeAnchor, let window,
              let clip = contentView as? CenteringClipView else { return }
        // Resizing can also move the viewport in screen coordinates.
        // Keep the image origin at the same screen point as the edges move.
        let offset = clip.convert(window.convertPoint(fromScreen: anchor), from: nil)
        let origin = CGPoint(x: clip.bounds.minX - (abs(offset.x) < 0.000001 ? 0 : offset.x),
                             y: clip.bounds.minY - (abs(offset.y) < 0.000001 ? 0 : offset.y))
        if clip.preservePosition(at: origin) { reflectScrolledClipView(clip) }
    }

    override func tile() {
        let clip = contentView as? CenteringClipView
        let previousSize = clip?.frame.size ?? .zero
        let previousBounds = clip?.bounds ?? .zero
        super.tile()
        defer { updateHoverScrollers() }
        guard let clip, previousSize.width > 0, previousSize.height > 0,
              clip.frame.width > 0, clip.frame.height > 0,
              clip.frame.size != previousSize else { return }
        if liveResizeAnchor != nil {
            restoreLiveResizePosition()
        } else {
            clip.preservePosition(from: previousBounds)
            reflectScrolledClipView(clip)
        }
    }

    override func magnify(with event: NSEvent) {
        gestureStarted?()
        (contentView as? CenteringClipView)?.clearResizePadding()
        super.magnify(with: event)
        updateLiveResizeAnchor()
    }

    override func scrollWheel(with event: NSEvent) {
        let controlPressed = event.modifierFlags.contains(.control)
        if !event.momentumPhase.isEmpty {
            if !suppressWheelMomentum && !controlPressed { super.scrollWheel(with: event) }
            return
        }
        if event.scrollingDeltaX != 0 || event.scrollingDeltaY != 0 {
            suppressWheelMomentum = controlPressed
        }
        guard controlPressed else {
            super.scrollWheel(with: event)
            return
        }
        // Wheel-up zooms in, independent of the natural scrolling preference.
        let delta = event.scrollingDeltaY * (event.isDirectionInvertedFromDevice ? 1 : -1)
        guard delta != 0 else { return }
        let steps = event.hasPreciseScrollingDeltas ? delta / 40 : delta
        let multiplier = pow(1.20, min(max(steps, -5), 5))
        let point = contentView.convert(event.locationInWindow, from: nil)
        wheelZoom?(multiplier, point)
    }
}

private final class ImageHoverScroller: NSScroller {
    private(set) var isTrackingMouse = false
    var trackingEnded: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        isTrackingMouse = true
        defer {
            isTrackingMouse = false
            trackingEnded?()
        }
        super.mouseDown(with: event)
    }
}

private final class CenteringClipView: NSClipView {
    // Extends the scrollable area with any blank space created by resizing.
    // This lets the previous image position remain visible even at an edge.
    private var resizeViewport: CGRect?

    override var documentRect: NSRect {
        guard let resizeViewport, let document = documentView?.frame else { return super.documentRect }
        return document.union(resizeViewport)
    }

    func preservePosition(from previousBounds: CGRect) {
        let origin = CGPoint(x: previousBounds.minX,
                             y: isFlipped ? previousBounds.minY : previousBounds.maxY - bounds.height)
        _ = preservePosition(at: origin)
    }

    func preservePosition(at origin: CGPoint) -> Bool {
        let viewport = CGRect(origin: origin, size: bounds.size)
        guard resizeViewport != viewport || bounds.origin != origin else { return false }
        resizeViewport = viewport
        scroll(to: origin)
        return true
    }

    func clearResizePadding() {
        resizeViewport = nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var bounds = super.constrainBoundsRect(proposedBounds)
        guard let document = documentView?.frame else { return bounds }
        if let resizeViewport {
            let area = document.union(resizeViewport)
            bounds.origin.x = min(max(proposedBounds.minX, area.minX), max(area.minX, area.maxX - bounds.width))
            bounds.origin.y = min(max(proposedBounds.minY, area.minY), max(area.minY, area.maxY - bounds.height))
            return bounds
        }
        if bounds.width > document.width { bounds.origin.x = document.midX - bounds.width / 2 }
        if bounds.height > document.height { bounds.origin.y = document.midY - bounds.height / 2 }
        return bounds
    }
}

private final class ImageCanvas: NSView {
    weak var scrollView: NSScrollView?
    var doubleClick: (() -> Void)?
    private var image: CGImage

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

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            doubleClick?()
        } else {
            window?.performDrag(with: event)
        }
    }
}
