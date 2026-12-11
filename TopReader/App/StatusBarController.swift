import AppKit

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let windows: WindowManager
    private let opener: OpenFileCoordinator
    private let dragMonitor: GlobalFileDragMonitor
    private let menu = NSMenu()

    var statusItemScreenFrame: CGRect? {
        guard let button = statusItem.button, let window = button.window, window.isVisible else { return nil }
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        return frame.width > 0 ? frame : nil
    }

    init(windows: WindowManager, opener: OpenFileCoordinator, dragMonitor: GlobalFileDragMonitor) {
        self.windows = windows
        self.opener = opener
        self.dragMonitor = dragMonitor
        super.init()
        menu.delegate = self
        statusItem.menu = menu
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "pin", accessibilityDescription: "TopReader")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "TopReader"
            let dropArea = StatusDropView(button: button) { [weak opener] urls in opener?.open(urls: urls) }
            button.addSubview(dropArea)
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add("打开文件…", action: #selector(openFile), to: menu)
        let dropZoneItem = add("拖拽时显示顶部悬浮框", action: #selector(toggleDropZone), to: menu)
        dropZoneItem.state = dragMonitor.isEnabled ? .on : .off
        menu.addItem(.separator())
        if windows.isEmpty {
            let emptyItem = NSMenuItem(title: "暂无打开的浮窗", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for entry in windows.entries {
                let item = add(entry.title, action: #selector(focus(_:)), to: menu)
                item.representedObject = entry.id
                item.toolTip = entry.path
                if entry.isPinned {
                    item.image = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: "已置顶")
                }
            }
        }
        let all = add("显示全部浮窗", action: #selector(showAll), to: menu)
        menu.autoenablesItems = false
        all.isEnabled = !windows.isEmpty
        menu.addItem(.separator())
        add("退出 TopReader", action: #selector(quit), to: menu)
    }

    @discardableResult
    private func add(_ title: String, action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func openFile() { opener.presentOpenPanel() }
    @objc private func toggleDropZone() { dragMonitor.toggleEnabled() }
    @objc private func showAll() { windows.bringAllToFront() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func focus(_ item: NSMenuItem) {
        guard let id = item.representedObject as? UUID else { return }
        windows.focus(windowID: id)
    }
}

private final class StatusDropView: NSView {
    private weak var button: NSStatusBarButton?
    private let onDrop: ([URL]) -> Void

    init(button: NSStatusBarButton, onDrop: @escaping ([URL]) -> Void) {
        self.button = button
        self.onDrop = onDrop
        super.init(frame: button.bounds)
        autoresizingMask = [.width, .height]
        registerForDraggedTypes([.fileURL])
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { nil }

    override func mouseDown(with event: NSEvent) { button?.mouseDown(with: event) }
    override func rightMouseDown(with event: NSEvent) { button?.rightMouseDown(with: event) }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        FileDrop.urls(from: sender).isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let urls = FileDrop.urls(from: sender)
        guard !urls.isEmpty else { return false }
        onDrop(urls)
        return true
    }
}
