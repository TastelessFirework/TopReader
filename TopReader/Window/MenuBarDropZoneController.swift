import AppKit
import TopReaderCore

@MainActor
final class MenuBarDropZoneController: NSObject {
    static let preferredSize = CGSize(width: 256, height: 52)

    var onDrop: (([URL]) -> Void)?
    var onDragConcluded: (() -> Void)?
    var isVisible: Bool { targetFrame != nil }

    private let panel = DropZonePanel()
    private let bar = DropZoneView(frame: CGRect(origin: .zero, size: preferredSize))
    private var targetFrame: CGRect?
    private var transition = 0

    override init() {
        super.init()
        panel.contentView = bar
        bar.onDrop = { [weak self] urls in
            guard let self else { return }
            hide(animated: false)
            onDragConcluded?()
            if !urls.isEmpty { onDrop?(urls) }
        }
        bar.onDragEnded = { [weak self] in
            guard let self, isVisible else { return }
            hide()
            onDragConcluded?()
        }
    }

    func show(on visibleFrame: CGRect, statusItemFrame: CGRect?) {
        let frame = WindowPlacementMath.dropZoneFrame(size: Self.preferredSize, visibleFrame: visibleFrame,
                                                     statusItemFrame: statusItemFrame)
        guard targetFrame != frame else { return }
        let wasShowing = isVisible
        transition += 1
        targetFrame = frame
        if wasShowing {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
            if !panel.isVisible { panel.alphaValue = 0 }
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
    }

    func hide(animated: Bool = true) {
        guard isVisible || (!animated && panel.isVisible) else { return }
        targetFrame = nil
        transition += 1
        bar.isHighlighted = false
        guard animated else {
            panel.orderOut(nil)
            return
        }
        let hidingTransition = transition
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self, self.transition == hidingTransition else { return }
                self.panel.orderOut(nil)
            }
        }
    }
}

private final class DropZonePanel: NSPanel {
    init() {
        super.init(contentRect: CGRect(origin: .zero, size: MenuBarDropZoneController.preferredSize),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class DropZoneView: NSVisualEffectView {
    var onDrop: (([URL]) -> Void)?
    var onDragEnded: (() -> Void)?
    var isHighlighted = false {
        didSet { if oldValue != isHighlighted { needsDisplay = true } }
    }
    private let icon = NSImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        material = .popover
        blendingMode = .behindWindow
        state = .active
        maskImage = NSImage(size: frame.size, flipped: false) { bounds in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 20, yRadius: 20).fill()
            return true
        }
        wantsLayer = true
        layer?.cornerRadius = 20
        layer?.masksToBounds = true
        registerForDraggedTypes([.fileURL])

        icon.image = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        icon.contentTintColor = .controlAccentColor
        icon.wantsLayer = true
        icon.layer?.cornerRadius = 10
        let label = NSTextField(labelWithString: "文件拖到这，置顶打开")
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.lineBreakMode = .byTruncatingTail
        let row = NSStackView(views: [icon, label])
        row.spacing = 10
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 30),
            icon.heightAnchor.constraint(equalToConstant: 30),
            row.centerXAnchor.constraint(equalTo: centerXAnchor),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            row.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16)
        ])
    }

    required init?(coder: NSCoder) { nil }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        super.updateLayer()
        layer?.borderWidth = isHighlighted ? 2 : 1
        layer?.borderColor = (isHighlighted ? NSColor.controlAccentColor : .separatorColor).cgColor
        icon.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(isHighlighted ? 0.28 : 0.14).cgColor
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        isHighlighted = sender.draggingPasteboard.types?.contains(.fileURL) == true
        return isHighlighted ? .copy : []
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { draggingEntered(sender) }
    override func draggingExited(_ sender: (any NSDraggingInfo)?) { isHighlighted = false }

    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        sender.draggingPasteboard.types?.contains(.fileURL) == true
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let urls = FileDrop.urls(from: sender)
        isHighlighted = false
        onDrop?(urls)
        return !urls.isEmpty
    }

    override func draggingEnded(_ sender: any NSDraggingInfo) {
        isHighlighted = false
        onDragEnded?()
    }
}
