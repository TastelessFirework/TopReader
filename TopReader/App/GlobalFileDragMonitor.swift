import AppKit
import TopReaderCore

@MainActor
final class GlobalFileDragMonitor {
    static let defaultsKey = "showsMenuBarDropZoneOnDrag"

    var statusItemFrameProvider: (() -> CGRect?)?
    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Self.defaultsKey)
            if oldValue != isEnabled { endDrag(animated: false) }
        }
    }

    private let dropZone: MenuBarDropZoneController
    private let defaults: UserDefaults
    private let pasteboard = NSPasteboard(name: .drag)
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var releaseTimer: Timer?
    private var metadataTask: Task<Void, Never>?
    private var observedChangeCount = 0
    private var startPoint: CGPoint?
    private var crossedThreshold = false
    private var acceptsFiles = false

    init(dropZone: MenuBarDropZoneController, defaults: UserDefaults = .standard) {
        self.dropZone = dropZone
        self.defaults = defaults
        defaults.register(defaults: [Self.defaultsKey: true])
        isEnabled = defaults.bool(forKey: Self.defaultsKey)
    }

    isolated deinit { stop() }

    func start() {
        guard globalMonitor == nil, localMonitor == nil else { return }
        observedChangeCount = pasteboard.changeCount
        dropZone.onDragConcluded = { [weak self] in self?.endDrag() }
        // AppKit delivers both event monitors on the main thread. Keep mouse events in order.
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) {
            [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            MainActor.assumeIsolated { self?.endDrag() }
            return event
        }
    }

    func stop() {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
        dropZone.onDragConcluded = nil
        endDrag(animated: false)
    }

    @discardableResult
    func toggleEnabled() -> Bool {
        isEnabled.toggle()
        return isEnabled
    }

    private func handle(_ event: NSEvent) {
        guard isEnabled else { return }
        switch event.type {
        case .leftMouseDown:
            beginPointerSession(at: NSEvent.mouseLocation)
        case .leftMouseDragged:
            trackDrag()
        case .leftMouseUp:
            endDrag()
        default:
            break
        }
    }

    private func beginPointerSession(at point: CGPoint) {
        // Do not overwrite observedChangeCount here: on fast drags or three-finger trackpad drags,
        // Finder can increment the drag pasteboard changeCount before the async global mouseDown arrives.
        metadataTask?.cancel()
        metadataTask = nil
        startPoint = point
        crossedThreshold = false
        acceptsFiles = false
        dismissZone(animated: false)
    }

    private func trackDrag() {
        guard NSEvent.pressedMouseButtons & 1 != 0 else { endDrag(); return }
        let point = NSEvent.mouseLocation
        if startPoint == nil { startPoint = point }
        let count = pasteboard.changeCount
        if count != observedChangeCount {
            observedChangeCount = count
            acceptsFiles = false
            metadataTask?.cancel()
            metadataTask = nil
            dismissZone(animated: false)
            evaluateCurrentDragPasteboard(changeCount: count)
        }
        updateZone(at: point)
    }

    private func evaluateCurrentDragPasteboard(changeCount count: Int) {
        guard pasteboard.types?.contains(.fileURL) == true else { return }
        guard #available(macOS 15.4, *) else {
            acceptsFiles = true
            return
        }
        metadataTask = Task { [weak self] in
            let accepted = await Self.detectSupportedFile(changeCount: count)
            guard !Task.isCancelled, let self else { return }
            self.applyEvaluationResult(accepted, for: count)
        }
    }

    private func applyEvaluationResult(_ accepted: Bool, for count: Int) {
        guard isEnabled, startPoint != nil, observedChangeCount == count,
              pasteboard.changeCount == count, NSEvent.pressedMouseButtons & 1 != 0 else { return }
        acceptsFiles = accepted
        updateZone(at: NSEvent.mouseLocation)
    }

    @available(macOS 15.4, *)
    private nonisolated static func detectSupportedFile(changeCount: Int) async -> Bool {
        let board = NSPasteboard(name: .drag)
        guard !Task.isCancelled, board.changeCount == changeCount else { return false }
        let items = board.pasteboardItems?.filter { $0.types.contains(.fileURL) } ?? []
        guard !items.isEmpty else { return board.types?.contains(.fileURL) == true }
        var missingMetadata = false
        for item in items {
            guard !Task.isCancelled, board.changeCount == changeCount else { return false }
            if let type = try? await item.detectedMetadata(for: [\.contentType]).contentType {
                if FileTypeDetector.kind(for: type) != nil { return true }
            } else {
                missingMetadata = true
            }
        }
        return missingMetadata
    }

    private func updateZone(at point: CGPoint) {
        if !crossedThreshold, let startPoint {
            crossedThreshold = WindowPlacementMath.exceedsDragThreshold(from: startPoint, to: point, threshold: 16)
        }
        guard crossedThreshold, acceptsFiles,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else { return }
        let anchor = statusItemFrameProvider?().flatMap { screen.frame.intersects($0) ? $0 : nil }
        dropZone.show(on: screen.visibleFrame, statusItemFrame: anchor)
        guard releaseTimer == nil else { return }
        let timer = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackDrag() }
        }
        releaseTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func dismissZone(animated: Bool) {
        releaseTimer?.invalidate()
        releaseTimer = nil
        dropZone.hide(animated: animated)
    }

    private func endDrag(animated: Bool = true) {
        metadataTask?.cancel()
        metadataTask = nil
        startPoint = nil
        crossedThreshold = false
        acceptsFiles = false
        observedChangeCount = pasteboard.changeCount
        dismissZone(animated: animated)
    }
}
