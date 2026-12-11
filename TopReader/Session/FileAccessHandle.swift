import Foundation

final class FileAccessHandle {
    let url: URL
    private var ownsSecurityScope: Bool

    init(url: URL) {
        self.url = url
        ownsSecurityScope = url.startAccessingSecurityScopedResource()
    }

    func close() {
        guard ownsSecurityScope else { return }
        ownsSecurityScope = false
        url.stopAccessingSecurityScopedResource()
    }

    deinit { close() }
}
