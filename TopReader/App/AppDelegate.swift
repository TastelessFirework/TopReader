import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let windows = WindowManager()
    private let dropZone = MenuBarDropZoneController()
    private lazy var opener = OpenFileCoordinator(windows: windows)
    private lazy var dragMonitor = GlobalFileDragMonitor(dropZone: dropZone)
    private var mainMenu: MainMenuController?
    private var statusBar: StatusBarController?

    func applicationWillFinishLaunching(_ notification: Notification) {
        windows.onDrop = { [weak self] urls in self?.opener.open(urls: urls) }
        dropZone.onDrop = { [weak self] urls in self?.opener.open(urls: urls) }
        mainMenu = MainMenuController(windows: windows, opener: opener, dragMonitor: dragMonitor)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let bar = StatusBarController(windows: windows, opener: opener, dragMonitor: dragMonitor)
        statusBar = bar
        dragMonitor.statusItemFrameProvider = { [weak bar] in bar?.statusItemScreenFrame }
        dragMonitor.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        dragMonitor.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func application(_ application: NSApplication, open urls: [URL]) {
        opener.open(urls: urls)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if windows.isEmpty {
            opener.presentOpenPanel()
        } else {
            windows.bringAllToFront()
        }
        return false
    }
}
