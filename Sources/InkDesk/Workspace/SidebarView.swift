import InkDeskCore
import SwiftUI

struct SidebarView: View {
    @ObservedObject var desk: WorkspaceModel
    @Binding var question: String
    @FocusState var active: Bool
    @State var list = Reading.stories
    var seed: String {
        desk.selected.isEmpty
            ? String(desk.manuscripts.current.text.suffix(900)) : String(desk.selected.suffix(900))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker(L10n.sidebar, selection: $desk.tab) {
                Text(L10n.readings).tag(SidebarTab.readings)
                Text(L10n.myShelf).tag(SidebarTab.library)
                Text(L10n.annotations).tag(SidebarTab.notes)
            }.labelsHidden().pickerStyle(.segmented)
            if desk.tab == .library {
                BookshelfView(store: desk.digital)
            } else {
                HStack {
                    TextField(L10n.queryPrompt, text: $question).textFieldStyle(.plain).focused($active)
                        .onSubmit { search() }
                    Button {
                        search()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.title2)
                    }
                    .buttonStyle(.plain).disabled(
                        question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || desk.pending[.research] != nil
                    ).help(L10n.sendQuery)
                }.padding(11).background(.background, in: RoundedRectangle(cornerRadius: 10))
                Text(L10n.onlyQuery(desk.researcher.rawValue)).font(.caption).foregroundStyle(.secondary)
                if !desk.status.isEmpty { Text(desk.status).foregroundStyle(.orange).textSelection(.enabled) }
                ForEach(AssistantMode.allCases, id: \.self) { mode in
                    if desk.pending[mode] != nil {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text(mode == .research ? L10n.searching : L10n.reviewing)
                            Spacer()
                            Button(L10n.cancel) { desk.cancel(mode) }
                        }
                    }
                }
                if desk.tab == .readings {
                    ScrollView {
                        VStack {
                            RelatedPassageView(store: desk.digital, text: seed)
                            Recommendations(books: list, open: $desk.book)
                        }
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 14) {
                                Color.clear.frame(height: 1).id("top")
                                if desk.manuscripts.current.notes.isEmpty {
                                    Text(L10n.emptyNotes).lineSpacing(6).foregroundStyle(.secondary).frame(
                                        maxWidth: .infinity, alignment: .leading
                                    ).padding(.top, 30)
                                }
                                ForEach(desk.manuscripts.current.notes) { n in AnnotationView(note: n) }
                            }
                        }.onChange(of: desk.manuscripts.current.notes.first?.id) {
                            proxy.scrollTo("top", anchor: .top)
                        }
                    }
                }
            }
        }.padding(17).frame(maxHeight: .infinity).background(Color(nsColor: .windowBackgroundColor))
            .task(id: seed) {
                let snapshot = seed
                try? await Task.sleep(for: .milliseconds(850))
                if !Task.isCancelled { list = Reading.order(Reading.stories, by: snapshot) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .lookup)) { _ in active = true }
    }
    func search() {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty && desk.pending[.research] == nil { desk.send(q) }
    }
}
extension Notification.Name { static let lookup = Notification.Name("lookup") }
struct ReaderSlot: View {
    @ObservedObject var desk: WorkspaceModel
    @ObservedObject var store: BookshelfModel
    @Binding var question: String
    var body: some View {
        if let volume = store.opened {
            VolumeReaderView(
                book: volume, store: store, back: { desk.backToPaper() }, shelf: { desk.books() }
            ).id(volume.id).frame(minWidth: 355, idealWidth: 452, maxWidth: 530)
        } else if let b = desk.book {
            ReadingPane(book: b) { desk.backToPaper() }.id(b.id).frame(
                minWidth: 355, idealWidth: 452, maxWidth: 530)
        } else {
            SidebarView(desk: desk, question: $question).frame(width: 345)
        }
    }
}
