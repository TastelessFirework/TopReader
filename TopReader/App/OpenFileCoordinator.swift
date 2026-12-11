import AppKit
import TopReaderCore

@MainActor
final class OpenFileCoordinator: NSObject, NSOpenSavePanelDelegate, NSWindowDelegate {
    private let windows: WindowManager
    private var openPanel: NSOpenPanel?
    private var errors: [DocumentError] = []
    private var errorAlert: NSAlert?

    init(windows: WindowManager) {
        self.windows = windows
    }

    func presentOpenPanel() {
        NSApp.activate()
        if let openPanel {
            openPanel.level = .modalPanel
            openPanel.makeKeyAndOrderFront(nil)
            return
        }
        let panel = NSOpenPanel()
        panel.title = "打开文件"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = FileTypeDetector.allowedContentTypes
        panel.delegate = self
        panel.level = .modalPanel
        panel.hidesOnDeactivate = true
        openPanel = panel
        panel.begin { [weak self, weak panel] result in
            guard let self, self.openPanel === panel else { return }
            self.openPanel = nil
            if result == .OK, let panel { self.open(urls: panel.urls) }
            self.showErrorsIfPossible()
        }
        if openPanel === panel, panel.isVisible {
            panel.makeKeyAndOrderFront(nil)
        }
    }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]))
        if isDirectory?.isDirectory == true { return isDirectory?.isPackage != true }
        return FileTypeDetector.kind(for: url) != nil
    }

    func open(urls: [URL]) {
        guard !urls.isEmpty else { return }
        // Retain the original URLs supplied by the system, including their sandbox grants.
        let handles = urls.map(FileAccessHandle.init)
        let screen = windows.activeVisibleFrame
        Task {
            var failures: [DocumentError] = []
            for access in handles {
                let url = access.url
                let path = FileTypeDetector.canonicalPath(for: url)
                if windows.focus(path: path) || windows.isOpening(path: path) {
                    access.close()
                    continue
                }
                guard let kind = FileTypeDetector.kind(for: url) else {
                    failures.append(.unsupportedFormat(fileName: url.lastPathComponent))
                    access.close()
                    continue
                }
                windows.beginOpening(path: path)
                let session = DocumentSession(kind: kind, access: access)
                defer { windows.finishOpening(path: path) }
                do {
                    let content = try await session.read()
                    session.store(content)
                    windows.show(session: session, content: content, path: path, screen: screen)
                } catch let error as DocumentError {
                    session.close()
                    failures.append(error)
                } catch {
                    session.close()
                    if !(error is CancellationError) {
                        failures.append(.corruptedOrUnreadable(fileName: url.lastPathComponent))
                    }
                }
            }
            errors.append(contentsOf: failures)
            showErrorsIfPossible()
        }
    }

    private func showErrorsIfPossible() {
        guard openPanel == nil, errorAlert == nil, !errors.isEmpty else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = errors.count == 1 ? "无法打开文件" : "部分文件无法打开"
        let message = errors.map { "\($0.fileName)：\($0.reason)" }.joined(separator: "\n")
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 360, height: min(160, max(34, errors.count * 24))))
        let text = NSTextView(frame: scroll.bounds)
        text.isEditable = false
        text.isSelectable = true
        text.isVerticallyResizable = true
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        text.drawsBackground = false
        text.textContainerInset = CGSize(width: 4, height: 4)
        text.textColor = .labelColor
        text.font = .systemFont(ofSize: NSFont.systemFontSize)
        text.string = message
        scroll.documentView = text
        scroll.hasVerticalScroller = true
        alert.accessoryView = scroll
        let button = alert.addButton(withTitle: "好")
        let window = alert.window
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.level = .floating
        button.target = self
        button.action = #selector(dismissError)
        errorAlert = alert
        errors.removeAll()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func dismissError() { errorAlert?.window.close() }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === errorAlert?.window else { return }
        errorAlert = nil
        Task { [weak self] in self?.showErrorsIfPossible() }
    }
}
