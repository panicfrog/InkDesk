import XCTest

@testable import InkDeskCore

final class ResourceTests: XCTestCase {
    func testCourseAndReadings() throws {
        let groups = try AppResources.course()
        XCTAssertEqual(groups.count, 12)
        XCTAssertEqual(groups.flatMap(\.exercises).count, 60)
        XCTAssertEqual(Reading.stories.count, 16)
        XCTAssertEqual(Reading.stories.filter { $0.link.isEmpty && !$0.prose.isEmpty }.count, 3)
        for story in Reading.stories where !story.link.isEmpty {
            XCTAssertEqual(URL(string: story.link)?.scheme, "https")
        }
        XCTAssertEqual(Reading.order(Reading.stories, by: "师父教我长生法术").first?.title, "续灯人")
        XCTAssertTrue(
            Reading.order(Reading.stories, by: "夜市里，商人走进茶楼和酒楼").first?.title.contains("东京梦华录") == true)
    }
    func testLocalizationsAndBaseReaderResources() {
        XCTAssertTrue(L10n.wordCount("321").contains("321"))
        for file in ["jszip.min", "epub-reader"] {
            XCTAssertNotNil(AppResources.bundle.url(forResource: file, withExtension: "js"))
        }
    }

    func testOriginalLayoutResources() throws {
        try XCTSkipUnless(
            ReaderRuntime.isAvailable, "EPUB.js missing. Run make prepare for full layout tests.")
        let scripts = try ReaderRuntime.scripts()
        XCTAssertEqual(scripts.count, 3)
        XCTAssertTrue(scripts.first?.contains("JSZip") == true)
        XCTAssertTrue(scripts.dropFirst().first?.contains("ePub") == true)
        XCTAssertTrue(scripts.last?.contains("window.startBook") == true)
    }
}
