import Foundation
import NaturalLanguage

package enum RelatedPassage {
    private static let excluded = (try? AppResources.load(Set<String>.self, from: "StopWords")) ?? []
    package static func match(_ q: String, volumes: [Volume], root: URL) -> (String, BookHit)? {
        var terms = [String]()
        if q.count <= 16 { terms.append(q) }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = q
        tokenizer.enumerateTokens(in: q.startIndex..<q.endIndex) { r, _ in
            let s = String(q[r])
            if (2...10).contains(s.count), !excluded.contains(s) { terms.append(s) }
            return true
        }
        let keywords = Array(terms.reversed().prefix(4)).sorted { $0.count > $1.count }
        for volume in volumes.prefix(12) {
            guard let db = try? TextIndex(root.appendingPathComponent(volume.id), readOnly: true) else {
                continue
            }
            for key in keywords {
                if Task.isCancelled { return nil }
                if let h = try? db.search(key, id: volume.id, limit: 1).first { return (key, h) }
            }
        }
        return nil

    }
}
