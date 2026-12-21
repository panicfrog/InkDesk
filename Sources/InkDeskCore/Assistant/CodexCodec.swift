import Foundation

enum CodexCodec: CLICodec {
    static func arguments(_ web: Bool) -> [String] {
        ["-a", "never"] + (web ? ["--search"] : []) + [
            "exec", "--ephemeral", "--ignore-user-config", "--skip-git-repo-check", "--sandbox", "read-only",
            "--disable", "shell_tool", "--disable", "plugins", "--disable", "multi_agent", "--disable",
            "multi_agent_v2",
            "-c", web ? "web_search=\"live\"" : "web_search=\"disabled\"", "--color", "never", "--json", "-",
        ]
    }
    static func decode(_ data: Data, web: Bool, ok: Bool) throws -> String {
        var lastReply: String?
        var searched = false
        var failure = ""
        for event in events(data) {
            let type = event["type"] as? String
            if type == "turn.failed" || type == "error" {
                failure =
                    (event["error"] as? [String: Any])?["message"] as? String ?? event["message"] as? String
                    ?? L10n.serviceError
            }
            guard let item = event["item"] as? [String: Any] else { continue }
            if type == "item.completed", item["type"] as? String == "web_search" { searched = true }
            if type == "item.completed", item["type"] as? String == "agent_message",
                let text = item["text"] as? String, !text.isEmpty
            {
                lastReply = text
            }
        }
        guard ok, let text = lastReply else {
            let hint = failure.lowercased()
            if hint.contains("limit") || hint.contains("quota") { throw ServiceError(L10n.quotaError) }
            if hint.contains("auth") || hint.contains("login") || hint.contains("401") {
                throw ServiceError(L10n.loginError)
            }
            throw ServiceError(L10n.codexError)
        }
        return answer(text, searched: searched, web: web)
    }
}
