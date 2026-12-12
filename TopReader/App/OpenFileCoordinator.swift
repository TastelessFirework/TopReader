import AppKit
import TopReaderCore

@MainActor
final class OpenFileCoordinator: NSObject, NSOpenSavePanelDelegate, NSWindowDelegate {
    private let windows: WindowManager
    private var openPanel: NSOpenPanel?
    private var errors: [DocumentError] = []
    private var errorPanel: OpenFailurePanel?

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
        guard openPanel == nil, errorPanel == nil, !errors.isEmpty else { return }
        let panel = OpenFailurePanel(errors: errors)
        panel.delegate = self
        let screen = windows.activeVisibleFrame
        panel.setFrameOrigin(CGPoint(x: screen.midX - panel.frame.width / 2,
                                     y: screen.midY - panel.frame.height / 2))
        errorPanel = panel
        errors.removeAll()
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === errorPanel else { return }
        errorPanel = nil
        Task { [weak self] in self?.showErrorsIfPossible() }
    }
}

private final class OpenFailurePanel: NSPanel {
    init(errors: [DocumentError]) {
        let detailsWidth: CGFloat = 360
        let maxDetailsHeight: CGFloat = 220
        let inset: CGFloat = 8
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = errors.count == 1 ? "无法打开文件" : "有 \(errors.count) 个文件无法打开"
        level = .modalPanel
        hidesOnDeactivate = true
        isReleasedWhenClosed = false
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true

        let details = NSTextView(frame: CGRect(x: 0, y: 0, width: detailsWidth, height: maxDetailsHeight))
        details.isEditable = false
        details.isSelectable = true
        details.drawsBackground = false
        details.textContainerInset = CGSize(width: inset, height: 0)
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacing = 6
        details.textStorage?.setAttributedString(NSAttributedString(
            string: errors.map(\.localizedDescription).joined(separator: "\n"),
            attributes: [.font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
                         .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraph]
        ))

        var textHeight = maxDetailsHeight
        if let layout = details.layoutManager, let container = details.textContainer {
            container.containerSize = CGSize(width: detailsWidth - 2 * inset, height: .greatestFiniteMagnitude)
            layout.ensureLayout(for: container)
            textHeight = ceil(layout.usedRect(for: container).maxY)
        }
        details.setFrameSize(CGSize(width: detailsWidth, height: textHeight))
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.scrollerStyle = .overlay
        scroll.hasVerticalScroller = textHeight > maxDetailsHeight
        scroll.documentView = details

        let button = NSButton(title: "好", target: self, action: #selector(performClose(_:)))
        button.keyEquivalent = "\r"

        let content = NSView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        button.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(scroll)
        content.addSubview(button)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.widthAnchor.constraint(equalToConstant: detailsWidth),
            scroll.heightAnchor.constraint(equalToConstant: min(textHeight, maxDetailsHeight)),
            button.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 16),
            button.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            button.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 80)
        ])
        contentView = content
        setContentSize(content.fittingSize)
        defaultButtonCell = button.cell as? NSButtonCell
        initialFirstResponder = button
    }

    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}
