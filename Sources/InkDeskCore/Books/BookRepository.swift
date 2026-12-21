import CryptoKit
import Foundation

package enum BookRepository {
    package static func importFile(_ url: URL, root: URL) throws -> Volume {
        let fm = FileManager.default
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 120 * 1024 * 1024
        else { throw EPUBParser.tooLarge }
        let bytes = try Data(contentsOf: url)
        let id = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let folder = root.appendingPathComponent(id)
        if let existing = volume(folder) { return existing }
        let (book, texts) = try EPUBParser.parse(
            bytes, fallback: url.deletingPathExtension().lastPathComponent, id: id)
        let temp = root.appendingPathComponent("." + UUID().uuidString)
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }
        try bytes.write(to: temp.appendingPathComponent("original.epub"))
        try JSONEncoder().encode(book).write(to: temp.appendingPathComponent("book.json"))
        try TextIndex(temp).fill(texts)
        try fm.moveItem(at: temp, to: folder)
        return book
    }
    package static func volume(_ dir: URL) -> Volume? {
        guard let bytes = try? Data(contentsOf: dir.appendingPathComponent("book.json")),
            let book = try? JSONDecoder().decode(Volume.self, from: bytes), book.id == dir.lastPathComponent,
            !book.chapters.isEmpty
        else { return nil }
        return book
    }
    package static func list(_ dir: URL) -> [Volume] {
        ((try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []).compactMap {
                volume($0)
            }.sorted { $0.title < $1.title }
    }
    package static func mark(_ dir: URL) -> PageMark {
        (try? JSONDecoder().decode(
            PageMark.self, from: Data(contentsOf: dir.appendingPathComponent("mark.json")))) ?? PageMark()
    }
    package static func save(_ mark: PageMark, at dir: URL) throws {
        try JSONEncoder().encode(mark).write(to: dir.appendingPathComponent("mark.json"), options: .atomic)
    }
}
