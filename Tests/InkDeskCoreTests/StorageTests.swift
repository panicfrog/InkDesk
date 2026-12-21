import XCTest

@testable import InkDeskCore

class SandboxTests: XCTestCase {
    let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: scratch) }
    func fixture(_ name: String) throws -> URL {
        try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "epub", subdirectory: "Fixtures"))
    }
}

final class StorageTests: SandboxTests {
    func testPreferenceMigrationOnlyFillsMissingKnownKeysOnce() throws {
        let suite = "InkDeskTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("Claude Code", forKey: "reader")
        let old: [String: Any] = ["reader": "Codex", "epub.size": 19, "unrelated": 42]
        AppPaths.importPreferences(from: old, into: defaults)
        XCTAssertEqual(defaults.string(forKey: "reader"), "Claude Code")
        XCTAssertEqual(defaults.integer(forKey: "epub.size"), 19)
        XCTAssertNil(defaults.object(forKey: "unrelated"))
        defaults.removeObject(forKey: "epub.size")
        AppPaths.importPreferences(from: old, into: defaults)
        XCTAssertNil(defaults.object(forKey: "epub.size"))
    }

    func testLegacyCopyKeepsOriginalAndNewerChanges() throws {
        let paths = AppPaths(support: scratch)
        let legacy = scratch.appendingPathComponent("JianghuInk")
        let oldStore = ManuscriptStore(file: legacy.appendingPathComponent("稿件.json"))
        let newStore = ManuscriptStore(file: paths.manuscripts)
        let original = Data(
            #"{"documents":[{"id":"88888888-1111-1111-1111-111111111111","title":"夜航","lesson":2,"text":"夜雨","notes":[{"id":"aaaaaaaa-1111-1111-1111-111111111111","date":300,"search":false,"excerpt":"夜","question":"评稿","response":"好"}]}],"index":0}"#
                .utf8)
        try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
        try original.write(to: oldStore.file)
        let book = try BookRepository.importFile(
            fixture("Sample-v3"), root: legacy.appendingPathComponent("书架"))
        try BookRepository.save(
            PageMark(chapter: 2, fraction: 0.61, cfi: "test"),
            at: legacy.appendingPathComponent("书架/" + book.id))
        try paths.migrateLegacyFiles()
        var archive = try newStore.load()
        XCTAssertEqual(archive.current.text, "夜雨")
        XCTAssertEqual(archive.current.lesson, 2)
        XCTAssertEqual(archive.current.notes.first?.response, "好")
        XCTAssertEqual(BookRepository.list(paths.library), [book])
        XCTAssertEqual(BookRepository.mark(paths.library.appendingPathComponent(book.id)).fraction, 0.61)
        archive.current.text = "雨停了"
        try newStore.save(archive)
        try paths.migrateLegacyFiles()
        XCTAssertEqual(try newStore.load().current.text, "雨停了")
        XCTAssertEqual(try Data(contentsOf: oldStore.file), original)
        XCTAssertEqual(paths.manuscripts.lastPathComponent, "manuscripts.json")
        XCTAssertEqual(paths.library.lastPathComponent, "library")
    }
    func testPartialMigrationDoesNotOverwriteNewStore() throws {
        let paths = AppPaths(support: scratch)
        let store = ManuscriptStore(file: paths.manuscripts)
        var work = ManuscriptCollection()
        work.current.text = "new"
        try store.save(work)
        try ManuscriptStore(file: scratch.appendingPathComponent("JianghuInk/稿件.json")).save(
            ManuscriptCollection())
        try paths.migrateLegacyFiles()
        XCTAssertEqual(try store.load().current.text, "new")
    }
    func testInvalidLibraryIsRetained() throws {
        let store = ManuscriptStore(file: scratch.appendingPathComponent("test.json"))
        let bad = Data(#"{"documents":[],"index":0}"#.utf8)
        try bad.write(to: store.file)
        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(try Data(contentsOf: store.file), bad)
    }
    func testAsyncNotesStayWithOriginalDraft() throws {
        var docs = ManuscriptCollection()
        let source = docs.current
        docs.documents.append(Story(title: "Another"))
        docs.index = 1
        docs.record(
            Note(search: false, question: "review", excerpt: "sample", response: "reply"), in: source.id)
        let store = ManuscriptStore(file: scratch.appendingPathComponent("test.json"))
        try store.save(docs)
        let saved = try store.load()
        XCTAssertTrue(saved.current.notes.isEmpty)
        XCTAssertEqual(saved.documents.first?.notes.first?.excerpt, "sample")
        XCTAssertTrue(saved.markdown.contains("reply"))
    }
}
