import XCTest

@testable import InkDeskCore

final class BookTests: SandboxTests {
    func testImportBothFormatsAndReopen() throws {
        for name in ["Sample-v2", "Sample-v3"] {
            let input = try fixture(name)
            let v = try BookRepository.importFile(input, root: scratch)
            XCTAssertEqual(v.chapters.count, 3)
            XCTAssertEqual(v.chapters[1].label, "其2 · 潮税")
            let dir = scratch.appendingPathComponent(v.id)
            let db = try TextIndex(dir, readOnly: true)
            for (word, index) in [("铜钉", 0), ("余阿婆", 1), ("汤圆", 2)] {
                XCTAssertEqual(try db.search(word, id: v.id).first?.section, index)
            }
            XCTAssertTrue(try db.search("✦\"", id: v.id).isEmpty)
            XCTAssertTrue(try db.chapter(0).contains("铁匠铺"))
            try BookRepository.save(PageMark(chapter: 1, fraction: 0.5, cfi: "cfi"), at: dir)
            XCTAssertEqual(try BookRepository.importFile(input, root: scratch), v)
            XCTAssertEqual(BookRepository.mark(dir).fraction, 0.5)
            XCTAssertEqual(BookRepository.mark(dir).cfi, "cfi")
        }
        XCTAssertEqual(BookRepository.list(scratch).count, 2)
    }
    func testExtractSelectedEntriesAndCheckCRC() throws {
        var bytes = try Data(contentsOf: fixture("Sample-v3"))
        let selected = try EPUBParser.entries(bytes) { $0 == "mimetype" || $0 == "META-INF/container.xml" }
        XCTAssertEqual(selected.count, 2)
        let mime = Data("application/epub+zip".utf8)
        XCTAssertEqual(selected["mimetype"], mime)
        XCTAssertTrue(try XCTUnwrap(selected["META-INF/container.xml"]).contains(Data("book.opf".utf8)))

        // EPUB stores the MIME type without compression. Change its bytes but keep the original CRC.
        let range = try XCTUnwrap(bytes.range(of: mime))
        bytes[range.lowerBound] ^= 1
        XCTAssertThrowsError(try EPUBParser.entries(bytes) { _ in true })
    }

    func testRejectUnsafeAndDuplicatePathsEvenWhenNotExtracted() throws {
        let bytes = try Data(contentsOf: fixture("Sample-v3"))
        let source = Data("OEBPS/chap/0.xhtml".utf8)
        for name in ["../XX/chap/0.xhtml", "OEBPS/chap/1.xhtml"] {
            var changed = bytes
            let replacement = Data(name.utf8)
            XCTAssertEqual(replacement.count, source.count)
            // Update both the local file header and the ZIP central directory.
            for _ in 0..<2 {
                let range = try XCTUnwrap(changed.range(of: source))
                changed.replaceSubrange(range, with: replacement)
            }
            XCTAssertThrowsError(try EPUBParser.entries(changed) { _ in false })
        }
    }

    func testInvalidImportMakesNoPartialBook() throws {
        let source = scratch.appendingPathComponent("broken.epub")
        try Data("broken".utf8).write(to: source)
        XCTAssertThrowsError(try BookRepository.importFile(source, root: scratch))
        XCTAssertTrue(BookRepository.list(scratch).isEmpty)
    }
    func testResolveChapterReference() {
        XCTAssertEqual(
            EPUBParser.resolve("../Chapters/1%20A.xhtml#n", against: "OPS/nav/toc.ncx"),
            "OPS/Chapters/1 A.xhtml")
        XCTAssertEqual(EPUBParser.resolve("../../private", against: "OPS/a.opf"), "")
    }
}
