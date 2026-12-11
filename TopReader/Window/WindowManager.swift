import AppKit
import TopReaderCore

@MainActor
final class WindowManager {
    struct Entry {
        let id: UUID
        let title: String
        let path: String
        let isPinned: Bool
    }

    private var windows: [UUID: FloatingWindowController] = [:]
    private var pathIndex: [String: UUID] = [:]
    private var opening: Set<String> = []
    private var recentOrder: [UUID] = []

    var onDrop: (([URL]) -> Void)?
    var isEmpty: Bool { windows.isEmpty }
    var key: FloatingWindowController? { NSApp.keyWindow?.windowController as? FloatingWindowController }
    var active: FloatingWindowController? { key ?? recentOrder.first.flatMap { windows[$0] } }

    var entries: [Entry] {
        recentOrder.compactMap { id in
            guard let window = windows[id] else { return nil }
            return Entry(id: id, title: window.session.url.lastPathComponent, path: window.session.url.path,
                         isPinned: window.isPinned)
        }
    }

    var activeVisibleFrame: CGRect {
        key?.window?.screen?.visibleFrame
            ?? NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })?.visibleFrame
            ?? NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1024, height: 768)
    }

    func isOpening(path: String) -> Bool { opening.contains(path) }
    func beginOpening(path: String) { opening.insert(path) }
    func finishOpening(path: String) { opening.remove(path) }

    @discardableResult
    func focus(path: String) -> Bool {
        guard let id = pathIndex[path], windows[id] != nil else { return false }
        focus(windowID: id)
        return true
    }

    func focus(windowID: UUID) {
        guard let controller = windows[windowID], let window = controller.window else { return }
        NSApp.activate()
        if window.isMiniaturized { window.deminiaturize(nil) }
        controller.showWindow(nil)
        window.makeKeyAndOrderFront(nil)
        markActive(windowID)
    }

    func bringAllToFront() {
        let order = recentOrder
        for id in order.reversed() {
            guard let window = windows[id]?.window else { continue }
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.orderFront(nil)
        }
        if let id = order.first { focus(windowID: id) }
    }

    func show(session: DocumentSession, content: LoadedDocumentContent, path: String, screen: CGRect) {
        let id = UUID()
        let size = WindowPlacementMath.initialSize(for: session.kind, screen: screen, imageSize: content.imageSize)
        let frame = WindowPlacementMath.frame(size: size, screen: screen, after: active?.window?.frame)
        let controller = FloatingWindowController(session: session, content: content, frame: frame)
        controller.onDrop = { [weak self] urls in self?.onDrop?(urls) }
        controller.onFocus = { [weak self] in self?.markActive(id) }
        controller.onClose = { [weak self] in self?.remove(id: id, path: path) }
        windows[id] = controller
        pathIndex[path] = id
        focus(windowID: id)
    }

    private func markActive(_ id: UUID) {
        recentOrder.removeAll { $0 == id }
        recentOrder.insert(id, at: 0)
    }

    private func remove(id: UUID, path: String) {
        pathIndex.removeValue(forKey: path)
        recentOrder.removeAll { $0 == id }
        windows.removeValue(forKey: id)
    }
}
