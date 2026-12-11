import AppKit

@MainActor
final class MainMenuController: NSObject, NSMenuItemValidation {
    private let windows: WindowManager
    private let opener: OpenFileCoordinator
    private let dragMonitor: GlobalFileDragMonitor

    init(windows: WindowManager, opener: OpenFileCoordinator, dragMonitor: GlobalFileDragMonitor) {
        self.windows = windows
        self.opener = opener
        self.dragMonitor = dragMonitor
        super.init()
        install()
    }

    private func install() {
        // AppKit otherwise inserts its own shortcut-bearing items into the Edit menu.
        UserDefaults.standard.register(defaults: [
            "NSDisabledDictationMenuItem": true,
            "NSDisabledCharacterPaletteMenuItem": true
        ])
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            main.addItem(item)
            item.submenu = menu
            return menu
        }

        let app = submenu("TopReader")
        app.addItem(item("关于 TopReader", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), target: NSApp))
        app.addItem(.separator())
        app.addItem(item("退出 TopReader", #selector(NSApplication.terminate(_:)), target: NSApp))

        let file = submenu("文件")
        file.addItem(item("打开文件…", #selector(openFile)))
        file.addItem(item("重新加载", #selector(reload)))
        file.addItem(.separator())
        file.addItem(item("关闭窗口", #selector(closeWindow)))

        let edit = submenu("编辑")
        let copy = NSMenuItem(title: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "")
        let selectAll = NSMenuItem(title: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "")
        edit.addItem(copy)
        edit.addItem(selectAll)
        edit.addItem(.separator())
        edit.addItem(item("查找…", #selector(find)))

        let view = submenu("视图")
        view.addItem(item("放大", #selector(zoomIn)))
        view.addItem(item("缩小", #selector(zoomOut)))
        view.addItem(item("重置缩放", #selector(resetZoom)))
        view.addItem(.separator())
        view.addItem(item("上一页", #selector(previousPDFPage)))
        view.addItem(item("下一页", #selector(nextPDFPage)))
        view.addItem(item("PDF 目录…", #selector(showPDFOutline)))
        view.addItem(.separator())
        view.addItem(item("切换 Markdown 视图", #selector(toggleMarkdown)))
        view.addItem(item("置顶", #selector(togglePinned)))
        view.addItem(item("跨 Space 跟随", #selector(toggleSpace)))
        view.addItem(item("自动隐藏标题栏", #selector(toggleTitlebarAutoHide)))
        view.addItem(item("降低透明度", #selector(lowerOpacity)))
        view.addItem(item("提高透明度", #selector(raiseOpacity)))
        view.addItem(item("重置透明度", #selector(resetOpacity)))
        view.addItem(.separator())
        view.addItem(item("拖拽时显示顶部悬浮框", #selector(toggleDropZone)))

        let window = submenu("窗口")
        window.addItem(item("最小化", #selector(minimizeWindow)))
        window.addItem(item("显示全部浮窗", #selector(bringAll)))
        NSApp.windowsMenu = window
        NSApp.mainMenu = main
    }

    private func item(_ title: String, _ action: Selector, target: AnyObject? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = target ?? self
        return item
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(openFile): return true
        case #selector(bringAll): return !windows.isEmpty
        case #selector(toggleDropZone):
            item.state = dragMonitor.isEnabled ? .on : .off
            return true
        default: break
        }
        guard let active = windows.key else {
            item.state = .off
            return false
        }
        switch item.action {
        case #selector(togglePinned): item.state = active.isPinned ? .on : .off
        case #selector(toggleSpace): item.state = active.followsActiveSpace ? .on : .off
        case #selector(toggleTitlebarAutoHide): item.state = active.autoHidesTitlebar ? .on : .off
        case #selector(toggleMarkdown): return active.canToggleMarkdown
        case #selector(previousPDFPage), #selector(nextPDFPage): return active.isPDF
        case #selector(showPDFOutline): return active.hasPDFOutline
        case #selector(reload): return !active.isReloading
        case #selector(find): return active.supportsFind
        default: break
        }
        return true
    }

    @objc private func openFile() { opener.presentOpenPanel() }
    @objc private func reload() { windows.key?.reload() }
    @objc private func closeWindow() { windows.key?.window?.performClose(nil) }
    @objc private func minimizeWindow() { windows.key?.window?.performMiniaturize(nil) }
    @objc private func bringAll() { windows.bringAllToFront() }
    @objc private func zoomIn() { windows.key?.zoomIn() }
    @objc private func zoomOut() { windows.key?.zoomOut() }
    @objc private func resetZoom() { windows.key?.resetZoom() }
    @objc private func nextPDFPage() { windows.key?.nextPDFPage() }
    @objc private func previousPDFPage() { windows.key?.previousPDFPage() }
    @objc private func showPDFOutline() { windows.key?.showPDFOutline() }
    @objc private func find() { windows.key?.find() }
    @objc private func toggleMarkdown() { windows.key?.toggleMarkdown() }
    @objc private func togglePinned() { windows.key?.togglePin() }
    @objc private func toggleSpace() { windows.key?.toggleSpace() }
    @objc private func toggleTitlebarAutoHide() { windows.key?.toggleTitlebarAutoHide() }
    @objc private func lowerOpacity() { windows.key?.changeOpacity(by: -0.1) }
    @objc private func raiseOpacity() { windows.key?.changeOpacity(by: 0.1) }
    @objc private func resetOpacity() { windows.key?.setOpacity(1) }
    @objc private func toggleDropZone() { dragMonitor.toggleEnabled() }
}
