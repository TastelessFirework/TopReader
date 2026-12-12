import AppKit
import TopReaderCore

final class FloatingWindowController: NSWindowController, NSWindowDelegate, NSPopoverDelegate {
    private static let titlebarAutoHideDefaultsKey = "autoHidesTitlebar"

    let session: DocumentSession
    var onFocus: (() -> Void)?
    var onClose: (() -> Void)?
    var onDrop: (([URL]) -> Void)?

    private let reader: any DocumentReaderViewController
    private let titlebar: MinimalTitlebarView
    private let defaults: UserDefaults
    private let notice = NSTextField(wrappingLabelWithString: "")
    private var noticeContainer: NSVisualEffectView!
    private let options = NSPopover()
    private let opacityValue = NSTextField(labelWithString: "100%")
    private let opacitySlider = NSSlider()
    private let spacesSwitch = NSButton(checkboxWithTitle: "跨 Space 跟随", target: nil, action: nil)
    private let titlebarSwitch = NSButton(checkboxWithTitle: "自动隐藏标题栏", target: nil, action: nil)
    private let reloadButton = NSButton(title: "重新加载", target: nil, action: nil)
    private var reloadTask: Task<Void, Never>?
    private var readerTop: NSLayoutConstraint?

    private(set) var isPinned = true
    private(set) var followsActiveSpace = true
    var autoHidesTitlebar: Bool { titlebar.autoHides }
    private(set) var opacity: CGFloat = 1
    var isReloading: Bool { reloadTask != nil }
    var supportsFind: Bool { reader.supportsFind }
    var canToggleMarkdown: Bool { session.kind == .markdown }
    var isPDF: Bool { session.kind == .pdf }
    var hasPDFOutline: Bool { (reader as? PDFReaderViewController)?.hasOutline == true }

    init(session: DocumentSession, content: LoadedDocumentContent, frame: CGRect, defaults: UserDefaults = .standard) {
        self.session = session
        self.defaults = defaults
        switch content {
        case let .image(image): reader = ImageReaderViewController(image: image)
        case let .pdf(pdf): reader = PDFReaderViewController(document: pdf)
        case let .text(text): reader = TextReaderViewController(text: text)
        case let .markdown(source, html): reader = MarkdownReaderViewController(source: source, html: html)
        }
        titlebar = MinimalTitlebarView(title: session.url.lastPathComponent, path: session.url.path,
                                      showsMarkdown: session.kind == .markdown)
        let panel = FloatingPanel(frame: frame)
        super.init(window: panel)
        panel.delegate = self
        panel.title = session.url.lastPathComponent
        panel.onDrop = { [weak self] urls in self?.onDrop?(urls) }
        NSApp.addWindowsItem(panel, title: panel.title, filename: false)
        installContent(in: panel)
        configureOptions()
        applyTitlebarAutoHide(defaults.bool(forKey: Self.titlebarAutoHideDefaultsKey))
        applyWindowState()
        if let markdown = reader as? MarkdownReaderViewController {
            markdown.onModeChanged = { [weak self, weak markdown] isSource in
                self?.titlebar.setMarkdownSource(isSource)
                self?.window?.makeFirstResponder(markdown?.preferredResponder)
            }
        }
        panel.initialFirstResponder = reader.preferredResponder
        panel.setFrame(frame, display: false)
    }

    required init?(coder: NSCoder) { nil }

    private func installContent(in panel: FloatingPanel) {
        let container = NSViewController()
        container.view = NSView()
        panel.contentViewController = container
        container.addChild(reader)
        let body = reader.view
        let highlight = DragHighlightView()
        highlight.isHidden = true
        panel.onDragHighlight = { [weak highlight] enabled in highlight?.isHidden = !enabled }

        let banner = NSVisualEffectView()
        banner.material = .popover
        banner.blendingMode = .withinWindow
        banner.isHidden = true
        noticeContainer = banner
        let dismiss = NSButton()
        dismiss.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "关闭提示")
        dismiss.isBordered = false
        dismiss.target = self
        dismiss.action = #selector(dismissNotice)
        dismiss.setAccessibilityLabel("关闭提示")
        notice.maximumNumberOfLines = 2
        notice.font = .systemFont(ofSize: 12)

        for v in [body, titlebar, banner, highlight] {
            v.translatesAutoresizingMaskIntoConstraints = false
            container.view.addSubview(v)
        }
        for v in [notice, dismiss] {
            v.translatesAutoresizingMaskIntoConstraints = false
            banner.addSubview(v)
        }
        let root = container.view
        let readerTop = body.topAnchor.constraint(equalTo: root.topAnchor, constant: MinimalTitlebarView.height)
        self.readerTop = readerTop
        NSLayoutConstraint.activate([
            titlebar.topAnchor.constraint(equalTo: root.topAnchor),
            titlebar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            titlebar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            readerTop,
            body.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            body.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            banner.topAnchor.constraint(equalTo: titlebar.bottomAnchor),
            banner.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            banner.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            notice.topAnchor.constraint(equalTo: banner.topAnchor, constant: 6),
            notice.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -6),
            notice.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 10),
            notice.trailingAnchor.constraint(equalTo: dismiss.leadingAnchor, constant: -8),
            dismiss.centerYAnchor.constraint(equalTo: banner.centerYAnchor),
            dismiss.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -10),
            highlight.topAnchor.constraint(equalTo: root.topAnchor),
            highlight.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            highlight.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            highlight.trailingAnchor.constraint(equalTo: root.trailingAnchor)
        ])
        titlebar.pin.target = self
        titlebar.pin.action = #selector(togglePin)
        titlebar.markdown.target = self
        titlebar.markdown.action = #selector(toggleMarkdown)
        titlebar.options.target = self
        titlebar.options.action = #selector(showOptions)
        titlebar.refresh(animate: false)
    }

    private func configureOptions() {
        options.behavior = .transient
        options.delegate = self
        let controller = NSViewController()
        controller.view = NSView(frame: CGRect(x: 0, y: 0, width: 230, height: 140))
        let label = NSTextField(labelWithString: "透明度")
        opacitySlider.minValue = 0.3
        opacitySlider.maxValue = 1
        opacitySlider.doubleValue = 1
        opacitySlider.target = self
        opacitySlider.action = #selector(opacityChanged)
        opacitySlider.isContinuous = true
        opacitySlider.setAccessibilityLabel("窗口透明度")
        opacitySlider.widthAnchor.constraint(equalToConstant: 95).isActive = true
        opacityValue.alignment = .right
        opacityValue.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let row = NSStackView(views: [label, opacitySlider, opacityValue])
        row.spacing = 5
        spacesSwitch.target = self
        spacesSwitch.action = #selector(toggleSpace)
        titlebarSwitch.target = self
        titlebarSwitch.action = #selector(toggleTitlebarAutoHide)
        reloadButton.target = self
        reloadButton.action = #selector(reloadFromOptions)
        let stack = NSStackView(views: [row, spacesSwitch, titlebarSwitch, reloadButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor, constant: 12),
            stack.topAnchor.constraint(equalTo: controller.view.topAnchor, constant: 12)
        ])
        options.contentSize = controller.view.frame.size
        options.contentViewController = controller
    }

    private func applyWindowState() {
        window?.level = isPinned ? .floating : .normal
        window?.collectionBehavior = followsActiveSpace ? [.canJoinAllSpaces, .fullScreenAuxiliary] : [.fullScreenAuxiliary]
        titlebar.setPinned(isPinned)
        spacesSwitch.state = followsActiveSpace ? .on : .off
    }

    @objc func togglePin() {
        isPinned.toggle()
        applyWindowState()
    }

    @objc func toggleSpace() {
        followsActiveSpace.toggle()
        applyWindowState()
    }

    @objc func toggleTitlebarAutoHide() {
        let enabled = !autoHidesTitlebar
        defaults.set(enabled, forKey: Self.titlebarAutoHideDefaultsKey)
        applyTitlebarAutoHide(enabled)
    }

    private func applyTitlebarAutoHide(_ enabled: Bool) {
        titlebar.autoHides = enabled
        titlebarSwitch.state = enabled ? .on : .off
        readerTop?.constant = enabled ? 0 : MinimalTitlebarView.height
    }

    func setOpacity(_ value: CGFloat) {
        opacity = WindowPlacementMath.clampedOpacity(value)
        window?.alphaValue = opacity
        opacitySlider.doubleValue = Double(opacity)
        opacityValue.stringValue = "\(Int((opacity * 100).rounded()))%"
    }

    func changeOpacity(by delta: CGFloat) { setOpacity(opacity + delta) }
    @objc private func opacityChanged() { setOpacity(CGFloat(opacitySlider.doubleValue)) }

    @objc private func showOptions() {
        if options.isShown {
            options.performClose(nil)
            return
        }
        reloadButton.isEnabled = !isReloading
        titlebar.optionsAreOpen = true
        options.show(relativeTo: titlebar.options.bounds, of: titlebar.options, preferredEdge: .minY)
    }

    @objc private func reloadFromOptions() {
        options.performClose(nil)
        reload()
    }

    func popoverDidClose(_ notification: Notification) { titlebar.optionsAreOpen = false }

    func zoomIn() { reader.zoomIn() }
    func zoomOut() { reader.zoomOut() }
    func resetZoom() { reader.resetZoom() }
    func nextPDFPage() { (reader as? PDFReaderViewController)?.nextPage() }
    func previousPDFPage() { (reader as? PDFReaderViewController)?.previousPage() }
    func showPDFOutline() { (reader as? PDFReaderViewController)?.showOutline(relativeTo: titlebar) }

    @objc func toggleMarkdown() {
        (reader as? MarkdownReaderViewController)?.toggleMode()
    }

    func find() {
        guard let textView = reader.preferredResponder as? NSTextView else { return }
        let sender = NSMenuItem()
        sender.tag = NSTextFinder.Action.showFindInterface.rawValue
        window?.makeFirstResponder(textView)
        textView.performTextFinderAction(sender)
    }

    func reload() {
        guard reloadTask == nil else { return }
        reloadButton.isEnabled = false
        reloadTask = Task { [weak self, session] in
            do {
                let snapshot = try await session.read()
                guard let self else { return }
                let state = reader.captureViewportState()
                reader.applyReloadedContent(snapshot, restoring: state)
                session.store(snapshot)
                dismissNotice()
            } catch let error as DocumentError {
                self?.showNotice("无法重新加载：\(error.reason)")
            } catch is CancellationError {
                // The window was closed while the file was being read.
            } catch {
                self?.showNotice("无法重新加载：\(error.localizedDescription)")
            }
            self?.reloadTask = nil
            self?.reloadButton.isEnabled = true
        }
    }

    private func showNotice(_ message: String) {
        notice.stringValue = message
        notice.toolTip = message
        noticeContainer.isHidden = false
        NSAccessibility.post(element: notice, notification: .layoutChanged)
    }

    @objc private func dismissNotice() { noticeContainer.isHidden = true }

    func windowDidBecomeKey(_ notification: Notification) {
        titlebar.refresh(animate: true)
        onFocus?()
    }

    func windowDidResignKey(_ notification: Notification) { titlebar.refresh(animate: true) }

    func windowWillClose(_ notification: Notification) {
        reloadTask?.cancel()
        options.close()
        session.close()
        if let window { NSApp.removeWindowsItem(window) }
        onClose?()
    }
}
