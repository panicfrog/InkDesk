import InkDeskCore
import XCTest

@testable import InkDesk

private struct TestProvider: AssistantProvider {
    func run(_ request: Request) async throws -> String {
        request.isSearch ? "source" : "review"
    }
}

final class WorkspaceTests: XCTestCase {
    @MainActor
    func testPendingSaveSurvivesReopening() async throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let paths = AppPaths(support: scratch)
        let desk = WorkspaceModel(paths: paths)
        desk.manuscripts.current.text = "夜航"
        desk.scheduleSave()
        desk.flush()
        let reopened = WorkspaceModel(paths: paths)
        XCTAssertEqual(reopened.manuscripts.current.text, "夜航")
        XCTAssertEqual(reopened.course.count, 12)
        XCTAssertTrue(reopened.status.isEmpty)
    }

    @MainActor
    func testReviewAndResearchSaveToTheRequestingDraft() async throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let paths = AppPaths(support: scratch)
        let desk = WorkspaceModel(paths: paths, makeProvider: { _ in TestProvider() })
        desk.manuscripts.current.text = "江面起了雾。"
        desk.selected = "起了雾"
        desk.send()
        desk.send("渡船")
        let jobs = Array(desk.pending.values)
        XCTAssertEqual(jobs.count, 2)
        desk.manuscripts.documents.append(Story(title: "next"))
        desk.manuscripts.index = 1
        for job in jobs { await job.value }
        let saved = try ManuscriptStore(file: paths.manuscripts).load()
        XCTAssertTrue(saved.current.notes.isEmpty)
        XCTAssertEqual(saved.documents.first?.text, "江面起了雾。")
        let notes = try XCTUnwrap(saved.documents.first?.notes)
        XCTAssertEqual(notes.first(where: { !$0.search })?.excerpt, "起了雾")
        XCTAssertEqual(notes.first(where: { $0.search })?.response, "source")
    }
}
