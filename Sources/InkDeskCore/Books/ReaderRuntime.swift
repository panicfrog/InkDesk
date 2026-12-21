import Foundation

package enum ReaderRuntime {
    private static let engine = "epub-0.3.93.min"
    package static var isAvailable: Bool {
        AppResources.bundle.url(forResource: engine, withExtension: "js") != nil
    }

    // WKWebView injects these in order. EPUB.js depends on JSZip.
    package static func scripts() throws -> [String] {
        try ["jszip.min", engine, "epub-reader"].map { name in
            guard let url = AppResources.bundle.url(forResource: name, withExtension: "js") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try String(contentsOf: url, encoding: .utf8)
        }
    }
}
