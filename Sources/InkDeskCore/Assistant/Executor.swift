import Foundation

package enum Executor: String, CaseIterable, Identifiable, Codable {
    case codex = "Codex"
    case claude = "Claude Code"
    case agy = "Antigravity"
    package var id: String { rawValue }
    package var name: String {
        switch self {
        case .codex: "codex"
        case .claude: "claude"
        case .agy: "agy"
        }
    }
    package var path: String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let paths =
            [
                "/opt/homebrew/bin", "/usr/local/bin", home + "/.local/bin", home + "/.antigravity/bin",
                home + "/.agy/bin", home + "/.antigravity/antigravity-cli/bin",
                "/Applications/Antigravity.app/Contents/Resources/app/bin",
            ] + (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let override = UserDefaults.standard.string(forKey: "path." + name) ?? ""
        return ([override] + paths.map { $0 + "/" + name }).first {
            $0.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: $0)
        }
    }
    package static var available: Executor { allCases.first { $0.path != nil } ?? .codex }

    var codec: any CLICodec.Type {
        switch self {
        case .codex: CodexCodec.self
        case .claude: ClaudeCodec.self
        case .agy: AntigravityCodec.self
        }
    }
}
