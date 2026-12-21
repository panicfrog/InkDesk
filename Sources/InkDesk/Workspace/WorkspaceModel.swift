import InkDeskCore
import SwiftUI

enum SidebarTab: Hashable { case readings, library, notes }
enum AssistantMode: CaseIterable { case review, research }

@MainActor
final class WorkspaceModel: ObservableObject {
    @Published var manuscripts = ManuscriptCollection()
    @Published var selected = ""
    private var positions = [UUID: NSRange]()
    func persistPosition() {
        if let view = editor { positions[manuscripts.current.id] = view.selectedRange() }
    }
    func restorePosition(_ v: NSTextView) {
        if let r = positions[manuscripts.current.id], NSMaxRange(r) <= (v.string as NSString).length {
            v.setSelectedRange(NSRange(location: NSMaxRange(r), length: 0))
            v.scrollRangeToVisible(v.selectedRange())
        }
    }
    @Published var tab: SidebarTab = .readings
    let digital: BookshelfModel
    @Published var book: Reading?
    func books() {
        book = nil
        digital.opened = nil
        tab = .library
        sidebar = true
    }
    @Published var sidebar = true
    weak var editor: NSTextView?
    func backToPaper() {
        book = nil
        digital.opened = nil
        if let e = editor {
            e.window?.makeFirstResponder(e)
            e.scrollRangeToVisible(e.selectedRange())
        }
    }
    @Published var pending = [AssistantMode: Task<Void, Never>]()
    @Published var status = ""
    @Published var saveError = ""
    @Published var reader = Executor.available {
        didSet { UserDefaults.standard.set(reader.rawValue, forKey: "reader") }
    }
    @Published var researcher = Executor.available {
        didSet { UserDefaults.standard.set(researcher.rawValue, forKey: "research") }
    }
    private let storage: ManuscriptStore
    private let makeProvider: (Executor) -> any AssistantProvider
    let course: [LessonGroup]
    var lesson: Exercise? {
        guard let i = manuscripts.current.lesson, i >= 0, course.indices.contains(i / 5),
            course[i / 5].exercises.indices.contains(i % 5)
        else { return nil }
        return course[i / 5].exercises[i % 5]
    }
    init(
        paths: AppPaths = .live,
        makeProvider: @escaping (Executor) -> any AssistantProvider = { CLIProvider($0) }
    ) {
        self.makeProvider = makeProvider
        var store = ManuscriptStore(file: paths.manuscripts)
        var warnings = [String]()
        do {
            try paths.migrateLegacyFiles()
        } catch {
            warnings.append(L10n.migrationError)
            if !FileManager.default.fileExists(atPath: paths.manuscripts.path) {
                store = ManuscriptStore(
                    file: paths.root.appendingPathComponent("recovery-\(UUID().uuidString).json"))
            }
        }
        do { manuscripts = try store.load() } catch {
            store = ManuscriptStore(
                file: paths.root.appendingPathComponent("recovery-\(UUID().uuidString).json"))
            warnings.append(L10n.recovery)
        }
        self.storage = store
        digital = BookshelfModel(root: paths.library)
        do { course = try AppResources.course() } catch {
            course = []
            warnings.append(L10n.courseError)
        }
        if let r = Executor(rawValue: UserDefaults.standard.string(forKey: "reader") ?? "") { reader = r }
        if let r = Executor(rawValue: UserDefaults.standard.string(forKey: "research") ?? "") {
            researcher = r
        }
        status = warnings.joined(separator: "\n")
    }
    private var deferredSave: Task<Void, Never>?
    func scheduleSave() {
        deferredSave?.cancel()
        deferredSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(320))
            if !Task.isCancelled { self?.save() }
        }
    }
    func flush() {
        if deferredSave != nil { save() }
    }
    func save() {
        deferredSave?.cancel()
        deferredSave = nil
        do {
            try storage.save(manuscripts)
            saveError = ""
        } catch { saveError = L10n.saveError }
    }
    func switchTo(_ pos: Int) {
        persistPosition()
        NSApp.keyWindow?.makeFirstResponder(nil)
        selected = ""
        manuscripts.index = pos
        book = nil
        digital.opened = nil
        save()
    }
    func create(_ index: Int? = nil) {
        if let n = index, let old = manuscripts.documents.firstIndex(where: { $0.lesson == n }) {
            switchTo(old)
            return
        }
        let name = index.map { course[$0 / 5].exercises[$0 % 5].title } ?? L10n.untitled
        manuscripts.documents.append(Story(title: name, lesson: index))
        switchTo(manuscripts.documents.count - 1)
    }
    func copyLesson(_ items: [Int]) {
        let parts = items.compactMap { n in manuscripts.documents.first(where: { $0.lesson == n - 1 })?.text }
        guard parts.count == items.count, parts.allSatisfy({ !$0.isEmpty }) else {
            status = L10n.noCopy
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(parts.joined(separator: "\n\n"), forType: .string)
        status = L10n.copied
    }
    func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "InkDesk.md"
        if panel.runModal() == .OK, let url = panel.url {
            do { try manuscripts.markdown.write(to: url, atomically: true, encoding: .utf8) } catch {
                status = L10n.exportError
            }
        }
    }
    func cancel(_ mode: AssistantMode) { pending[mode]?.cancel() }
    func send(_ query: String? = nil) {
        let mode: AssistantMode = query == nil ? .review : .research
        guard pending[mode] == nil else { return }
        sidebar = true
        book = nil
        digital.opened = nil
        tab = .notes
        let engine = mode == .research ? researcher : reader
        guard
            let job = AssistantJob(
                story: manuscripts.current, selected: selected, query: query, focus: lesson?.focus)
        else { return }
        let runner = makeProvider(engine)
        status = ""
        pending[mode] = Task {
            defer { pending[mode] = nil }
            do {
                let note = try await job.execute(using: runner, label: engine.rawValue)
                guard !Task.isCancelled else { return }
                manuscripts.record(note, in: job.storyID)
                save()
                if job.storyID != manuscripts.current.id { status = L10n.answerSaved(job.title) }
            } catch { if !Task.isCancelled { status = error.localizedDescription } }
        }
    }
}
