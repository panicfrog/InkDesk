import Foundation

enum AntigravityCodec: CLICodec {
    static func arguments(_ web: Bool) -> [String] {
        ["--input-format", "stream-json", "--output-format", "stream-json"]
    }

    static func input(_ prompt: String) throws -> Data {
        let event: [String: Any] = ["event": "user", "message": ["content": prompt]]
        return try JSONSerialization.data(withJSONObject: event) + Data([10])
    }

    static func decode(_ data: Data, web: Bool, ok: Bool) throws -> String {
        var text = ""
        var searched = false
        for event in events(data) {
            if let step = event["step_update"] as? [String: Any], let tool = step["tool_name"] as? String,
                ["search_web", "web_search", "google_search"].contains(tool),
                step["state"] as? String == "DONE"
            {
                searched = true
            }
            if let result = event["result"] as? [String: Any], result["status"] as? String == "SUCCESS" {
                text = result["response"] as? String ?? ""
            }
        }
        guard ok, !text.isEmpty else { throw ServiceError(L10n.invalidAnswer(Executor.agy.rawValue)) }
        return answer(text, searched: searched, web: web)
    }
}
