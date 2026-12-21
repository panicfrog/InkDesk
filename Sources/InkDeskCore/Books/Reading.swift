import Foundation

package struct Reading: Identifiable, Hashable, Decodable {
    package let title, detail, words, link, anchor, prose: String
    package var id: String { title + link }
    package init(
        _ t: String, _ d: String, _ tags: String, _ u: String = "", _ a: String = "", prose: String = ""
    ) {
        title = t
        detail = d
        words = tags
        link = u
        anchor = a
        self.prose = prose
    }
    package func score(_ text: String) -> Int {
        words.split(separator: " ").reduce(0) { $0 + (text.contains($1) ? $1.count + 1 : 0) }
    }
    package static func order(_ books: [Reading], by raw: String) -> [Reading] {
        let text = String(raw.suffix(900))
        let scores: [Int] = books.map { $0.score(text) }
        let order: [Int] = books.indices.sorted { left, right in
            if scores[left] == scores[right] { return left < right }
            return scores[left] > scores[right]
        }
        return order.map { books[$0] }
    }
    package static let stories: [Reading] = (try? AppResources.load([Reading].self, from: "Readings")) ?? []
}
