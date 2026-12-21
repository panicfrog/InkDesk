import InkDeskCore
import SwiftUI

struct BookshelfView: View {
    @ObservedObject var store: BookshelfModel
    var body: some View {
        VStack(spacing: 11) {
            HStack {
                Text(L10n.myShelf).font(.headline)
                Spacer()
                if store.loading { ProgressView().controlSize(.small) }
                Button(L10n.importBook) { store.pick() }.disabled(store.loading)
            }
            if store.volumes.isEmpty {
                Spacer()
                Image(systemName: "books.vertical").font(.system(size: 38, weight: .light)).foregroundStyle(
                    .secondary)
                Text(L10n.bookHeading).font(.headline)
                Text(L10n.bookWelcome).font(.callout).foregroundStyle(.secondary).lineSpacing(4).padding(
                    .horizontal, 14)
                Spacer()
            } else {
                TextField(L10n.bookSearch, text: $store.query).textFieldStyle(.roundedBorder)
                    .onChange(of: store.query) { store.find(store.query) }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        let q = store.query.trimmingCharacters(in: .whitespacesAndNewlines)
                        let matches = store.volumes.filter {
                            q.isEmpty || $0.title.localizedCaseInsensitiveContains(q)
                                || $0.author.localizedCaseInsensitiveContains(q)
                        }
                        ForEach(matches) { book in
                            Button {
                                store.select(book)
                            } label: {
                                HStack {
                                    Image(systemName: "book.closed").foregroundStyle(.tint)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(book.title).font(.headline)
                                        Text(
                                            [book.author, L10n.chapterCount(String(book.chapters.count))]
                                                .filter { !$0.isEmpty }.joined(separator: " · ")
                                        ).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                                }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(
                                    .background, in: RoundedRectangle(cornerRadius: 10)
                                ).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                        if store.searching { ProgressView().controlSize(.small) }
                        if !store.searching && matches.isEmpty && store.hits.isEmpty {
                            Text(L10n.noMatches).foregroundStyle(.secondary)
                        }
                        ForEach(store.hits) { hit in
                            if let book = store.volumes.first(where: { $0.id == hit.volume }),
                                book.chapters.indices.contains(hit.section)
                            {
                                Button {
                                    store.select(book, hit: hit)
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(book.title + " · " + book.chapters[hit.section].label).font(
                                            .caption
                                        ).foregroundStyle(.secondary)
                                        Text(hit.preview).lineSpacing(4)
                                        Divider()
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            if !store.message.isEmpty {
                Text(store.message).foregroundStyle(.orange).font(.callout).textSelection(.enabled)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
