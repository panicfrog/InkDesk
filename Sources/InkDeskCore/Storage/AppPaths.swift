import Foundation

package struct AppPaths: Sendable {
    package static let live = AppPaths(support: URL.applicationSupportDirectory)
    let support: URL
    package init(support: URL) { self.support = support }

    package var root: URL { support.appendingPathComponent("InkDesk", isDirectory: true) }
    package var manuscripts: URL { root.appendingPathComponent("manuscripts.json") }
    package var library: URL { root.appendingPathComponent("library", isDirectory: true) }
    var migrationStamp: URL { root.appendingPathComponent(".migration-v1") }

    /// Never change the old store. If a copy is interrupted, only the staging path is incomplete.
    package func migrateLegacyFiles() throws {
        let fm = FileManager.default
        let legacy = support.appendingPathComponent("JianghuInk")
        guard !fm.fileExists(atPath: migrationStamp.path), fm.fileExists(atPath: legacy.path) else { return }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let staging = root.appendingPathComponent(".migration-" + UUID().uuidString)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: staging) }

        func copyMissing(_ source: URL, _ destination: URL) throws {
            guard fm.fileExists(atPath: source.path), !fm.fileExists(atPath: destination.path) else { return }
            let copy = staging.appendingPathComponent(UUID().uuidString)
            try fm.copyItem(at: source, to: copy)
            try fm.moveItem(at: copy, to: destination)
        }
        try copyMissing(legacy.appendingPathComponent("稿件.json"), manuscripts)
        let oldShelf = legacy.appendingPathComponent("书架")
        if fm.fileExists(atPath: oldShelf.path) {
            try fm.createDirectory(at: library, withIntermediateDirectories: true)
            for entry in try fm.contentsOfDirectory(
                at: oldShelf, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            {
                try copyMissing(entry, library.appendingPathComponent(entry.lastPathComponent))
            }
        }
        try Data().write(to: migrationStamp, options: .atomic)
    }

    package static func importPreferences() {
        let defaults = UserDefaults.standard
        importPreferences(from: defaults.persistentDomain(forName: "local.jianghu.inkdesk"), into: defaults)
    }

    static func importPreferences(from old: [String: Any]?, into defaults: UserDefaults) {
        guard !defaults.bool(forKey: "didImportLegacySettings") else { return }
        if let old {
            for key in [
                "reader", "research", "reading.size", "epub.size", "epub.plain", "path.codex", "path.claude",
                "path.agy",
            ] {
                if let value = old[key], defaults.object(forKey: key) == nil {
                    defaults.set(value, forKey: key)
                }
            }
        }
        defaults.set(true, forKey: "didImportLegacySettings")
    }
}
