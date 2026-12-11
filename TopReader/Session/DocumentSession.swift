import Foundation
import TopReaderCore

@MainActor
final class DocumentSession {
    let kind: DocumentKind
    private let access: FileAccessHandle
    private(set) var content: LoadedDocumentContent?
    private(set) var isClosed = false

    var url: URL { access.url }

    init(kind: DocumentKind, access: FileAccessHandle) {
        self.kind = kind
        self.access = access
    }

    func read() async throws -> LoadedDocumentContent {
        guard !isClosed else { throw CancellationError() }
        let snapshot = try await DocumentLoader.load(url: url, kind: kind)
        try Task.checkCancellation()
        guard !isClosed else { throw CancellationError() }
        return snapshot
    }

    func store(_ snapshot: LoadedDocumentContent) {
        guard !isClosed else { return }
        content = snapshot
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        content = nil
        access.close()
    }
}
