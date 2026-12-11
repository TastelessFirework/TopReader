import AppKit

@MainActor
enum FileDrop {
    static func urls(from sender: any NSDraggingInfo) -> [URL] {
        sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL] ?? []
    }
}

final class FloatingPanel: NSPanel, NSDraggingDestination {
    var onDrop: (([URL]) -> Void)?
    var onDragHighlight: ((Bool) -> Void)?

    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isMovableByWindowBackground = false
        minSize = CGSize(width: 280, height: 200)
        standardWindowButton(.zoomButton)?.isHidden = true
        registerForDraggedTypes([.fileURL])
        setFrame(frame, display: false)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let accepted = !FileDrop.urls(from: sender).isEmpty
        onDragHighlight?(accepted)
        return accepted ? .copy : []
    }

    func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { draggingEntered(sender) }

    func draggingExited(_ sender: (any NSDraggingInfo)?) { onDragHighlight?(false) }

    func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        !FileDrop.urls(from: sender).isEmpty
    }

    func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        onDragHighlight?(false)
        let urls = FileDrop.urls(from: sender)
        guard !urls.isEmpty, let onDrop else { return false }
        onDrop(urls)
        return true
    }
}

final class DragHighlightView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(0.85).setStroke()
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), xRadius: 9, yRadius: 9)
        path.lineWidth = 3
        path.stroke()
    }
}
