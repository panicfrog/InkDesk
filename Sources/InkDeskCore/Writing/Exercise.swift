import Foundation

package struct Exercise: Decodable, Sendable {
    package let title, prompt, focus: String
}

package struct LessonGroup: Decodable, Sendable {
    package struct Reference: Decodable, Sendable {
        package let title, url: String
    }
    package let title, focus, goal, question, suggestion: String
    package let readings: [Reference]
    package let exercises: [Exercise]
}
