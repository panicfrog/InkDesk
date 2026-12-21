import InkDeskCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class BookshelfModel: ObservableObject {
    let root: URL
    init(root: URL) {
        self.root = root
        self.volumes = BookRepository.list(root)
    }
    @Published var volumes: [Volume]
    @Published var opened: Volume?
    @Published var message = ""
    @Published var loading = false
    @Published var hits = [BookHit]()
    @Published var searching = false
    @Published var query = ""
    var searchJump: BookHit?
    var lookup: Task<Void, Never>?
    var selectedTerm = ""
    func select(_ v: Volume, hit: BookHit? = nil, term: String? = nil) {
        searchJump = hit
        selectedTerm = hit == nil ? "" : term ?? query.trimmingCharacters(in: .whitespacesAndNewlines)
        opened = v
    }
    func pick() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "epub") ?? .data]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = L10n.addBook
        guard panel.runModal() == .OK else { return }
        add(panel.urls)
    }
    func add(_ files: [URL]) {
        guard !loading else { return }
        loading = true
        message = ""
        query = ""
        find("")
        Task {
            defer { loading = false }
            for url in files {
                do {
                    let root = self.root
                    let v = try await Task.detached(priority: .userInitiated) {
                        try BookRepository.importFile(url, root: root)
                    }.value
                    volumes.removeAll { $0.id == v.id }
                    volumes.insert(v, at: 0)
                    if files.count == 1 { select(v) }
                } catch { message = url.lastPathComponent + " · " + error.localizedDescription }
            }
        }
    }
    func find(_ raw: String) {
        lookup?.cancel()
        hits = []
        searching = false
        let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        searching = true
        let root = self.root
        let ids = volumes.map { $0.id }
        lookup = Task {
            try? await Task.sleep(for: .milliseconds(230))
            if Task.isCancelled { return }
            let work = Task.detached(priority: .userInitiated) { () throws -> [BookHit] in
                var all = [BookHit]()
                for id in ids {
                    try Task.checkCancellation()
                    let db = try TextIndex(root.appendingPathComponent(id), readOnly: true)
                    all += try db.search(term, id: id)
                }
                return all
            }
            let res = await withTaskCancellationHandler(
                operation: { await work.result }, onCancel: { work.cancel() })
            if Task.isCancelled { return }
            searching = false
            switch res {
            case .success(let h): hits = h
            case .failure(let e): message = e.localizedDescription
            }
        }
    }
}
