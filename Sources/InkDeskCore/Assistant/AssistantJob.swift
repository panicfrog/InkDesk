import Foundation

package struct AssistantJob {
    package let storyID: UUID
    package let title: String
    let request: Request
    let excerpt: String
    let question: String
    package init?(story: Story, selected: String, query: String?, focus: String?) {
        storyID = story.id
        title = story.title
        if let query {
            guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            request = .search(query)
            excerpt = ""
            question = query
        } else {
            let text = selected.isEmpty ? String(story.text.suffix(1800)) : selected
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            excerpt = text
            question =
                selected.isEmpty
                ? (story.text.count > 1800 ? L10n.reviewTail : L10n.reviewAll) : L10n.reviewSelection
            request = .read(text, focus ?? L10n.freeWriting)
        }
    }
    package func execute(using provider: any AssistantProvider, label: String) async throws -> Note {
        let answer = try await provider.run(request)
        try Task.checkCancellation()
        return Note(
            search: request.isSearch, question: question, excerpt: excerpt, response: answer, provider: label)
    }
}
