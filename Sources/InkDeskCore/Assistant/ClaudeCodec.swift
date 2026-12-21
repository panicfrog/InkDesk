import Foundation

enum ClaudeCodec: CLICodec {
    static func arguments(_ web: Bool) -> [String] {
        [
            "-p", "--no-session-persistence", "--output-format", "stream-json", "--verbose",
            "--strict-mcp-config", "--setting-sources", "user", "--permission-mode", "dontAsk", "--tools",
            web ? "WebSearch,WebFetch" : "",
        ] + (web ? ["--allowedTools", "WebSearch,WebFetch"] : [])
    }

    static func decode(_ data: Data, web: Bool, ok: Bool) throws -> String {
        var text = ""
        var searched = false
        for event in events(data) {
            let message = event["message"] as? [String: Any]
            let content = message?["content"] as? [[String: Any]] ?? []
            if content.contains(where: {
                $0["type"] as? String == "tool_use" && $0["name"] as? String == "WebSearch"
            }) {
                searched = true
            }
            if event["type"] as? String == "result", event["is_error"] as? Bool != true {
                text = event["result"] as? String ?? ""
            }
        }
        guard ok, !text.isEmpty else { throw ServiceError(L10n.invalidAnswer(Executor.claude.rawValue)) }
        return answer(text, searched: searched, web: web)
    }
}
