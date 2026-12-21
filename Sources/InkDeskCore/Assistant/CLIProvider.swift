import Foundation

package struct CLIProvider: AssistantProvider {
    let kind: Executor
    private let path: String
    package init(_ kind: Executor, path: String? = nil) {
        self.kind = kind
        self.path = path ?? kind.path ?? ""
    }
    package func run(_ request: Request) async throws -> String {
        guard !path.isEmpty else { throw ServiceError(L10n.missingProvider(kind.name)) }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = kind.codec.arguments(request.isSearch)
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        for key in [
            "CODEX_THREAD_ID", "CODEX_INTERNAL_ORIGINATOR_OVERRIDE", "CODEX_MANAGED_BY_NPM", "OPENAI_API_KEY",
            "CODEX_API_KEY",
        ] { env[key] = nil }
        p.environment = env
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(
            at: base, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let work = base.appendingPathComponent("empty")
        try fm.createDirectory(
            at: work, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: base) }
        p.currentDirectoryURL = work
        let input = base.appendingPathComponent("request")
        let output = base.appendingPathComponent("response")
        try kind.codec.input(request.prompt).write(to: input)
        try Data().write(to: output)
        let a = try FileHandle(forReadingFrom: input)
        let b = try FileHandle(forWritingTo: output)
        defer {
            try? a.close()
            try? b.close()
        }
        p.standardInput = a
        p.standardOutput = b
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { throw ServiceError(L10n.launchError(kind.rawValue)) }
        defer { if p.isRunning { p.terminate() } }
        let limit = Date().addingTimeInterval(180)
        while p.isRunning {
            try Task.checkCancellation()
            guard Date() < limit else { throw ServiceError(L10n.timeout) }
            try await Task.sleep(for: .milliseconds(150))
        }
        try Task.checkCancellation()
        return try kind.codec.decode(
            Data(contentsOf: output), web: request.isSearch, ok: p.terminationStatus == 0)
    }
}
