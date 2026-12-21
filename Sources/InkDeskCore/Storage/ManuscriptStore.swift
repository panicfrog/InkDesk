import Foundation

package struct ManuscriptStore {
    package let file: URL
    package init(file: URL) { self.file = file }
    package func save(_ library: ManuscriptCollection) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(library).write(to: file, options: .atomic)
    }
    package func load() throws -> ManuscriptCollection {
        guard FileManager.default.fileExists(atPath: file.path) else { return ManuscriptCollection() }
        let value = try JSONDecoder().decode(ManuscriptCollection.self, from: Data(contentsOf: file))
        guard value.documents.indices.contains(value.index),
            Set(value.documents.map(\.id)).count == value.documents.count
        else { throw ServiceError(L10n.invalidDocument) }
        return value
    }
}

extension ManuscriptCollection {
    package var markdown: String {
        var text = ""
        for s in documents {
            text += "\n# " + s.title + "\n\n" + s.text + "\n"
            for n in s.notes {
                text +=
                    "\n## " + n.question + " · " + n.date.formatted() + "\n" + n.excerpt + "\n\n" + n.response
                    + "\n"
            }
        }
        return text
    }
}
