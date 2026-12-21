import InkDeskCore
import SwiftUI

struct WorkspaceView: View {
    @StateObject private var desk: WorkspaceModel

    init(desk: @autoclosure @escaping () -> WorkspaceModel = WorkspaceModel()) {
        _desk = StateObject(wrappedValue: desk())
    }

    @State var prefs = false
    @State var question = ""
    @State var reading = false
    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Menu(L10n.drafts) {
                        Button(L10n.newDraft) { desk.create() }.keyboardShortcut("n")
                        Button(L10n.openBook) {
                            desk.books()
                            desk.digital.pick()
                        }.keyboardShortcut("o")
                        Button(L10n.exportAll) { desk.export() }.keyboardShortcut(
                            "e", modifiers: [.command, .shift])
                        if let k = desk.manuscripts.current.lesson, k > 0 {
                            Button(L10n.copyLast) { desk.copyLesson([k]) }
                            if let group = [33: [31, 32, 33], 49: [46, 47, 48, 49], 52: [50, 51, 52]][k] {
                                Button(L10n.copyRelated) { desk.copyLesson(group) }
                            }
                        }
                        Divider()
                        ForEach(Array(desk.manuscripts.documents.enumerated()), id: \.element.id) { n, d in
                            Button(
                                (desk.manuscripts.index == n ? "✓ " : "")
                                    + (d.title.isEmpty ? L10n.unnamed : d.title)
                            ) { desk.switchTo(n) }
                        }
                    }.fixedSize()
                    Menu(L10n.inspiration) {
                        ForEach(desk.course.indices, id: \.self) { i in
                            Menu(desk.course[i].title) {
                                ForEach(desk.course[i].exercises.indices, id: \.self) { j in
                                    Button(desk.course[i].exercises[j].title) { desk.create(i * 5 + j) }
                                }
                            }
                        }
                    }.fixedSize()
                    Spacer()
                    Button(L10n.shelf, systemImage: "books.vertical") { desk.books() }.keyboardShortcut(
                        "b", modifiers: [.command, .shift])
                    Button(L10n.research, systemImage: "magnifyingglass") {
                        desk.book = nil
                        desk.digital.opened = nil
                        desk.sidebar = true
                        desk.tab = .notes
                        DispatchQueue.main.async {
                            NotificationCenter.default.post(name: .lookup, object: nil)
                        }
                    }.keyboardShortcut("k")
                    Button {
                        desk.backToPaper()
                        desk.sidebar.toggle()
                    } label: {
                        Image(systemName: "sidebar.right")
                    }.keyboardShortcut("l", modifiers: [.command, .shift]).help(L10n.hideSidebar)
                    Button {
                        prefs = true
                    } label: {
                        Image(systemName: "gearshape")
                    }.help(L10n.chooseAgent).keyboardShortcut(",")
                }.buttonStyle(.borderless).padding(.horizontal, 25).padding(.vertical, 17)
                Divider()
                TextField(
                    L10n.title,
                    text: Binding(
                        get: { desk.manuscripts.current.title },
                        set: {
                            desk.manuscripts.current.title = $0
                            desk.scheduleSave()
                        })
                ).textFieldStyle(.plain).font(.system(size: 25, weight: .semibold, design: .serif)).padding(
                    .horizontal, 31
                ).padding(.top, 24).padding(.bottom, 10)
                if let task = desk.lesson, let i = desk.manuscripts.current.lesson {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(task.prompt).lineSpacing(4)
                        DisclosureGroup(L10n.relatedBooks, isExpanded: $reading) {
                            let group = desk.course[i / 5]
                            VStack(alignment: .leading, spacing: 6) {
                                Text(task.focus)
                                ForEach(group.readings, id: \.title) { ref in
                                    if !ref.url.isEmpty, let u = URL(string: ref.url) {
                                        if u.host == "read.douban.com" {
                                            Link(ref.title, destination: u)
                                        } else {
                                            Button(ref.title) {
                                                desk.sidebar = true
                                                desk.digital.opened = nil
                                                desk.book = Reading(ref.title, "", "", ref.url)
                                            }.buttonStyle(.link)
                                        }
                                    } else {
                                        Text(ref.title)
                                    }
                                }
                                Text(group.question)
                                Text(group.suggestion)
                            }.frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                        }
                    }.foregroundStyle(.secondary).padding(.horizontal, 30).padding(.vertical, 6)
                }
                ZStack(alignment: .topLeading) {
                    if desk.manuscripts.current.text.isEmpty {
                        Text(L10n.startWriting).font(.system(size: 19, design: .serif)).foregroundStyle(
                            .tertiary
                        ).padding(.leading, 31).padding(.top, 16).allowsHitTesting(false)
                    }
                    ManuscriptEditor(desk: desk, docID: desk.manuscripts.current.id).id(
                        desk.manuscripts.current.id)
                }
                Divider()
                HStack {
                    Text(
                        desk.saveError.isEmpty
                            ? L10n.wordCount(String(desk.manuscripts.current.text.count)) : desk.saveError
                    ).foregroundStyle(.secondary).font(.caption)
                    Spacer()
                    Text(desk.reader.rawValue).font(.caption).foregroundStyle(.secondary)
                    Button(desk.selected.isEmpty ? L10n.quickReview : L10n.selectedReview) { desk.send() }
                        .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(
                            .return, modifiers: .command
                        )
                        .disabled(
                            desk.manuscripts.current.text.trimmingCharacters(in: .whitespacesAndNewlines)
                                .isEmpty || desk.pending[.review] != nil)
                }.padding(.horizontal, 22).padding(.vertical, 12)
            }.background(Color(nsColor: .textBackgroundColor))
            if desk.sidebar {
                Divider()
                ReaderSlot(desk: desk, store: desk.digital, question: $question)
            }
        }.tint(Color(red: 0.13, green: 0.47, blue: 0.43)).frame(minWidth: 930, minHeight: 575)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification))
        { _ in desk.flush() }
            .onDisappear { desk.flush() }
            .sheet(isPresented: $prefs) { ExecutorSettingsView(desk: desk) }
            .onChange(of: desk.manuscripts.current.id) {
                question = ""
                reading = false
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) {
                _ in
                desk.flush()
                desk.cancel(.review)
                desk.cancel(.research)
            }
    }
}
