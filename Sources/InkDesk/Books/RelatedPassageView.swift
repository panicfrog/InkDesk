import InkDeskCore
import SwiftUI

struct RelatedPassageView: View {
    @ObservedObject var store: BookshelfModel
    let text: String
    @State private var pick: BookHit?
    @State private var term = ""
    var body: some View {
        Group {
            if let h = pick, let book = store.volumes.first(where: { $0.id == h.volume }),
                book.chapters.indices.contains(h.section)
            {
                Button {
                    store.select(book, hit: h, term: term)
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(L10n.sourceBook(term)).font(.caption).foregroundStyle(.secondary)
                        Text(book.title + "  /  " + book.chapters[h.section].label).font(.headline)
                        Text(h.preview).lineLimit(3).lineSpacing(4)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(14).background(
                        Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain).padding(.bottom, 12)
            } else {
                Color.clear.frame(height: 1)
            }
        }.task(id: text) {
            let q = String(text.suffix(240))
            guard q.count >= 2, !store.volumes.isEmpty else {
                pick = nil
                return
            }
            let volumes = store.volumes
            try? await Task.sleep(for: .milliseconds(1250))
            if Task.isCancelled { return }
            let root = store.root
            let task = Task.detached(priority: .utility) {
                RelatedPassage.match(q, volumes: volumes, root: root)
            }
            let result = await withTaskCancellationHandler(
                operation: { await task.value }, onCancel: { task.cancel() })
            if !Task.isCancelled {
                term = result?.0 ?? ""
                pick = result?.1
            }
        }
    }
}
