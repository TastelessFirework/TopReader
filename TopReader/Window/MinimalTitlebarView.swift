import AppKit

final class MinimalTitlebarView: NSView {
    static let height: CGFloat = 34

    let pin = NSButton()
    let options = NSButton()
    let markdown = NSButton()

    private let filename = NSTextField(labelWithString: "")
    private let tint = TitlebarMaterial()
    private let controls = NSStackView()

    private var mouseIsOver = false
    private var isDragging = false
    var autoHides = false { didSet { syncPointerAndRefresh() } }
    var optionsAreOpen = false { didSet { syncPointerAndRefresh() } }

    init(title: String, path: String, showsMarkdown: Bool) {
        super.init(frame: .zero)
        filename.stringValue = title
        filename.toolTip = path
        filename.font = .systemFont(ofSize: 12, weight: .medium)
        filename.lineBreakMode = .byTruncatingMiddle
        filename.alignment = .center
        filename.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        filename.maximumNumberOfLines = 1

        tint.material = .titlebar
        tint.blendingMode = .withinWindow
        tint.state = .followsWindowActiveState
        configure(options, symbol: "ellipsis.circle", label: "窗口选项")
        setPinned(true)
        setMarkdownSource(false)
        controls.orientation = .horizontal
        controls.spacing = 3
        if showsMarkdown { controls.addArrangedSubview(markdown) }
        controls.addArrangedSubview(options)
        controls.addArrangedSubview(pin)
        for part in [tint, filename, controls] {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        NSLayoutConstraint.activate([
            tint.leadingAnchor.constraint(equalTo: leadingAnchor), tint.trailingAnchor.constraint(equalTo: trailingAnchor),
            tint.topAnchor.constraint(equalTo: topAnchor), tint.bottomAnchor.constraint(equalTo: bottomAnchor),
            filename.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 53),
            filename.trailingAnchor.constraint(equalTo: controls.leadingAnchor, constant: -6),
            filename.centerYAnchor.constraint(equalTo: centerYAnchor),
            controls.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            controls.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: Self.height)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(applicationFocusChanged),
                                               name: NSApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(applicationFocusChanged),
                                               name: NSApplication.didResignActiveNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    private func configure(_ button: NSButton, symbol: String, label: String) {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.toolTip = label
        button.setAccessibilityLabel(label)
        if button.constraints.isEmpty {
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 24), button.heightAnchor.constraint(equalToConstant: 24)
            ])
        }
    }

    func setPinned(_ value: Bool) {
        configure(pin, symbol: value ? "pin.fill" : "pin.slash", label: value ? "取消置顶" : "置顶")
    }

    func setMarkdownSource(_ source: Bool) {
        configure(markdown, symbol: source ? "doc.richtext" : "chevron.left.forwardslash.chevron.right",
                  label: source ? "查看渲染" : "查看源文")
    }

    override func updateTrackingAreas() {
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                      owner: self))
        super.updateTrackingAreas()
    }

    override func mouseEntered(with event: NSEvent) {
        mouseIsOver = true
        refresh(animate: true)
    }

    override func mouseExited(with event: NSEvent) {
        mouseIsOver = false
        refresh(animate: true)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if autoHides && !showsControls { return nil }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        isDragging = true
        refresh(animate: true)
        window?.performDrag(with: event)
        isDragging = false
        syncPointerAndRefresh()
    }

    private func syncPointerAndRefresh() {
        if let location = window?.mouseLocationOutsideOfEventStream {
            mouseIsOver = bounds.contains(convert(location, from: nil))
        }
        refresh(animate: true)
    }

    @objc private func applicationFocusChanged() { refresh(animate: true) }

    private var showsControls: Bool {
        mouseIsOver || optionsAreOpen || isDragging || (!autoHides && window?.isKeyWindow == true && NSApp.isActive)
    }

    func refresh(animate: Bool) {
        let expanded = showsControls
        // Invisible buttons should not intercept a first click on an inactive panel.
        for button in [pin, options, markdown] { button.isEnabled = expanded }
        let trafficLights = [window?.standardWindowButton(.closeButton), window?.standardWindowButton(.miniaturizeButton)]
        for button in trafficLights { button?.isHidden = autoHides && !expanded }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animate ? 0.15 : 0
            controls.animator().alphaValue = expanded ? 1 : 0
            filename.animator().alphaValue = expanded ? 1 : (autoHides ? 0 : 0.55)
            tint.animator().alphaValue = expanded ? 1 : (autoHides ? 0 : 0.30)
            for button in trafficLights { button?.animator().alphaValue = expanded ? 1 : (autoHides ? 0 : 0.38) }
        }
    }
}

private final class TitlebarMaterial: NSVisualEffectView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
