import Foundation

package struct BookError: LocalizedError {
    package let reason: String
    package init(_ s: String) { reason = s }
    package var errorDescription: String? { reason }
}
package struct Volume: Identifiable, Codable, Equatable {
    package let id, title, author: String
    package let chapters: [Section]
    package struct Section: Codable, Equatable {
        package let label, href: String
        package let spine: Int
    }
}
package struct PageMark: Codable {
    package var chapter = 0
    package var fraction = 0.0
    package var cfi = ""
    package init(chapter: Int = 0, fraction: Double = 0, cfi: String = "") {
        self.chapter = chapter
        self.fraction = fraction
        self.cfi = cfi
    }
}
package struct BookHit: Identifiable {
    package var id: String { "\(volume)-\(section)" }
    package let volume: String
    package let section: Int
    package let preview: String
}
