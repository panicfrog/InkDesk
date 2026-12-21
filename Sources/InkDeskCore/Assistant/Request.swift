import Foundation

package struct ServiceError: LocalizedError {
    package var errorDescription: String?
    package init(_ description: String) { errorDescription = description }
}
package enum Request {
    case read(String, String)
    case search(String)
    package var isSearch: Bool {
        if case .search = self { return true }
        return false
    }
    package var prompt: String {
        switch self {
        case .read(let excerpt, let task):
            return L10n.reviewPrompt + "\n" + task + "\n" + L10n.excerpt + "\n" + excerpt
        case .search(let question):
            return L10n.researchPrompt + "\n" + question
        }
    }
}
package protocol AssistantProvider: Sendable {
    func run(_ request: Request) async throws -> String
}
