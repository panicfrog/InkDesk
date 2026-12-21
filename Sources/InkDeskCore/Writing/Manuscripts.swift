import Foundation

package struct Note: Codable, Identifiable {
    package var id = UUID()
    package var date = Date()
    package var search: Bool
    package var question, excerpt, response: String
    package var provider: String?
    package init(search: Bool, question: String, excerpt: String, response: String, provider: String? = nil) {
        self.search = search
        self.question = question
        self.excerpt = excerpt
        self.response = response
        self.provider = provider
    }
}
package struct Story: Codable, Identifiable {
    package init(title: String, lesson: Int? = nil) {
        self.title = title
        self.lesson = lesson
    }
    package var id = UUID()
    package var title: String
    package var lesson: Int?
    package var text = ""
    package var notes: [Note] = []
}
package struct ManuscriptCollection: Codable {
    package init() {}
    package var documents = [Story(title: L10n.firstDraft)]
    package var index = 0
    package var current: Story {
        get { documents[index] }
        set { documents[index] = newValue }
    }
    package mutating func record(_ note: Note, in id: UUID) {
        if let i = documents.firstIndex(where: { $0.id == id }) { documents[i].notes.insert(note, at: 0) }
    }
}
