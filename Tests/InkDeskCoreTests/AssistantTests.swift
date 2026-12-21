import XCTest

@testable import InkDeskCore

private struct EchoProvider: AssistantProvider {
    func run(_ request: Request) async throws -> String { request.prompt }
}
final class AssistantTests: XCTestCase {
    func testResearchDoesNotIncludeDraft() async throws {
        var s = Story(title: "secret-title")
        s.text = "secret-text"
        let job = try XCTUnwrap(
            AssistantJob(story: s, selected: "secret-selection", query: "fact", focus: "secret-focus"))
        let n = try await job.execute(using: EchoProvider(), label: "fixture")
        XCTAssertTrue(n.excerpt.isEmpty)
        XCTAssertFalse(n.response.contains("secret"))
        XCTAssertTrue(n.response.contains("fact"))
    }
    func testReviewSelectionAndBoundedTail() throws {
        var s = Story(title: "draft")
        s.text = "before" + String(repeating: "字", count: 1800)
        let job = try XCTUnwrap(AssistantJob(story: s, selected: "", query: nil, focus: nil))
        XCTAssertEqual(job.excerpt.count, 1800)
        XCTAssertFalse(job.request.prompt.contains("before"))
        let clip = try XCTUnwrap(AssistantJob(story: s, selected: "chosen", query: nil, focus: nil))
        XCTAssertEqual(clip.excerpt, "chosen")
        XCTAssertNil(AssistantJob(story: s, selected: "", query: "  ", focus: nil))
    }
    func testDecodersAndTransport() throws {
        let events: [Executor: String] = [
            .codex: #"{"type":"item.completed","item":{"type":"web_search"}}"# + "\n"
                + #"{"type":"item.completed","item":{"type":"agent_message","text":"https://example.org"}}"#,
            .claude: #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"WebSearch"}]}}"#
                + "\n" + #"{"type":"result","result":"https://example.org","is_error":false}"#,
            .agy: #"{"event":"step_update","step_update":{"state":"DONE","tool_name":"search_web"}}"# + "\n"
                + #"{"event":"result","result":{"status":"SUCCESS","response":"https://example.org"}}"#,
        ]
        for kind in Executor.allCases {
            let sample = try XCTUnwrap(events[kind])
            for search in [false, true] {
                XCTAssertEqual(
                    try kind.codec.decode(Data(sample.utf8), web: search, ok: true), "https://example.org")
                XCTAssertFalse(kind.codec.arguments(search).contains("secret"))
                XCTAssertThrowsError(try kind.codec.decode(Data(), web: search, ok: false))
            }
            let input = try kind.codec.input("secret")
            if kind == .agy {
                let request = try XCTUnwrap(JSONSerialization.jsonObject(with: input) as? [String: Any])
                XCTAssertEqual(request["event"] as? String, "user")
            } else {
                XCTAssertEqual(String(decoding: input, as: UTF8.self), "secret")
            }
            let noSearch = String(sample.split(separator: "\n").last!)
            XCTAssertTrue(try kind.codec.decode(Data(noSearch.utf8), web: true, ok: true).hasPrefix("未确认"))
        }
    }
    func testProcessAndCancellation() async throws {
        let fixture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: fixture) }
        let source = """
            #!/bin/sh
            data=$(cat)
            case "$data" in
              *slow-test*) exec /bin/sleep 4 ;;
              *sample*) echo '{"type":"item.completed","item":{"type":"agent_message","text":"received"}}' ;;
              *) exit 1 ;;
            esac
            """
        try Data(source.utf8).write(to: fixture)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: fixture.path)
        let cli = CLIProvider(.codex, path: fixture.path)
        let answer = try await cli.run(.read("sample", ""))
        XCTAssertEqual(answer, "received")
        let job = Task { try await cli.run(.read("slow-test", "")) }
        try await Task.sleep(for: .milliseconds(100))
        job.cancel()
        do {
            _ = try await job.value
            XCTFail("expected cancellation")
        } catch is CancellationError {}
    }
}
