import Foundation

package enum AppResources {
    // SwiftPM places the bundle beside the executable. Finder apps keep it in Contents/Resources.
    package static let bundle: Bundle = {
        if let directory = Bundle.main.resourceURL,
            let pack = Bundle(url: directory.appendingPathComponent("InkDesk_InkDeskCore.bundle"))
        {
            return pack
        }
        return Bundle.module
    }()
    package static func load<T: Decodable>(_ type: T.Type, from name: String) throws -> T {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(type, from: Data(contentsOf: url))
    }
    package static func course() throws -> [LessonGroup] {
        let value = try load([LessonGroup].self, from: "Course")
        guard !value.isEmpty, value.allSatisfy({ $0.readings.count == 2 && $0.exercises.count == 5 }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return value
    }
}
