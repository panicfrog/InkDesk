import InkDeskCore
import SwiftUI

struct VolumeReaderView: View {
    let book: Volume
    @ObservedObject var store: BookshelfModel
    let back: () -> Void
    let shelf: () -> Void
    @State private var index = 0
    @State private var cfi = ""
    @State private var query = ""
    @State private var fraction = 0.0
    @State private var original = false
    @State private var attempted = false
    @State private var started = false
    @State private var busy = true
    @State private var request = ""
    @State private var error = ""
    @State private var bodyText = ""
    @State private var pageKey = UUID()
    @AppStorage("epub.size") var size: Double = 18
    @AppStorage("epub.plain") var plain = false
    var dir: URL { store.root.appendingPathComponent(book.id) }
    func write(_ n: Int, _ position: Double, _ spot: String) {
        do { try BookRepository.save(PageMark(chapter: n, fraction: position, cfi: spot), at: dir) } catch {
            self.error = L10n.markError
        }
    }
    func clean(_ n: Int, at pos: Double = 0, word: String = "") {
        guard book.chapters.indices.contains(n) else { return }
        do {
            let content = try TextIndex(dir, readOnly: true).chapter(n)
            if started && index != n { cfi = "" }
            index = n
            fraction = pos
            query = word
            bodyText = content
            pageKey = UUID()
            original = false
            write(n, pos, "")
        } catch { self.error = L10n.pageError }
    }
    func render() {
        error = ""
        busy = true
        request = ""
        original = true
        attempted = true
    }
    func open() {
        guard !started else { return }
        started = true
        let mark = BookRepository.mark(dir)
        index = book.chapters.indices.contains(mark.chapter) ? mark.chapter : 0
        cfi = mark.cfi
        if let hit = store.searchJump {
            cfi = ""
            clean(hit.section, word: store.selectedTerm)
        } else if !plain, ReaderRuntime.isAvailable, mark.fraction == 0 || !cfi.isEmpty {
            render()
        } else {
            clean(index, at: mark.fraction)
            if !cfi.isEmpty && !plain { write(index, mark.fraction, cfi) }
        }
    }
    func step(_ move: Int) {
        if original { request = move > 0 ? "next" : "prev" } else { clean(index + move) }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(L10n.returnToWriting, systemImage: "chevron.left", action: back).keyboardShortcut(
                    .escape, modifiers: [])
                Spacer()
                Button(L10n.shelf, action: shelf)
                Menu(L10n.layout) {
                    Button(L10n.smallerFont) { size = max(14, size - 2) }
                    Button(L10n.biggerFont) { size = min(30, size + 2) }
                    Divider()
                    Button(L10n.textMode) {
                        plain = true
                        cfi = ""
                        if original { clean(index) }
                    }
                    Button(L10n.originalMode) {
                        plain = false
                        attempted = false
                        cfi = ""
                        query = ""
                        write(index, 0, "")
                        render()
                    }.disabled(original || !ReaderRuntime.isAvailable)
                }.fixedSize()
            }.padding(14).buttonStyle(.borderless)
            Divider()
            HStack {
                Menu {
                    ForEach(book.chapters.indices, id: \.self) { n in
                        Button((n == index ? "✓ " : "") + book.chapters[n].label) {
                            if original { request = String(book.chapters[n].spine) } else { clean(n) }
                        }
                    }
                } label: {
                    Label(book.chapters[index].label, systemImage: "list.bullet").lineLimit(1)
                }
                .menuStyle(.borderlessButton).disabled(original && busy)
                Text("\(index+1) / \(book.chapters.count)").font(.caption).foregroundStyle(.secondary)
            }.padding(12)
            if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.orange).padding(5) }
            if started {
                if original {
                    EPUBWebView(
                        directory: dir, spine: book.chapters[index].spine, cfi: cfi,
                        size: size,
                        update: { n, loc in
                            if let row = book.chapters.firstIndex(where: { $0.spine == n }) {
                                index = row
                                cfi = loc
                                write(row, 0, loc)
                            }
                        },
                        failure: {
                            error = L10n.modeError
                            clean(index)
                        }, busy: $busy, request: $request
                    ).overlay { if busy { ProgressView() } }
                } else {
                    let row = index
                    ChapterTextView(value: bodyText, query: query, size: size, fraction: fraction) { f in
                        guard !original, index == row else { return }
                        if f > 0 { cfi = "" }
                        write(row, f, (f == 0 && !plain && store.searchJump == nil) ? cfi : "")
                    }.id(pageKey)
                }
            } else {
                Spacer()
            }
            Divider()
            HStack {
                Button(original ? L10n.previousPage : L10n.previousChapter) { step(-1) }.disabled(
                    original ? busy : index == 0)
                Spacer()
                Text(book.title).lineLimit(1).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(original ? L10n.nextPage : L10n.nextChapter) { step(1) }.disabled(
                    original ? busy : index + 1 == book.chapters.count)
            }.padding(12)
            if !original && !plain && !attempted && ReaderRuntime.isAvailable {
                Button(L10n.useLayout) {
                    cfi = ""
                    render()
                }.font(.caption).buttonStyle(.link).padding(.bottom, 7)
            }
        }.onAppear { open() }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .textBackgroundColor))
    }
}
