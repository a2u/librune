import XCTest

@testable import Librune

final class BrandTests: XCTestCase {
    func testStandaloneNotesKeepTheirStoredSource() throws {
        for name in ["Papyro", "Listral"] {
            let old = Excerpt(source: name, quote: "Papyro")
            let data = try JSONEncoder().encode(old)
            let note = try JSONDecoder().decode(Excerpt.self, from: data)
            XCTAssertEqual(note.displaySource, "Librune")
            XCTAssertEqual(note.source, name)
            XCTAssertEqual(note.quote, "Papyro")
            XCTAssertTrue(note.markdown.hasPrefix("## Librune"))
            XCTAssertTrue(note.matches(shade: -1, query: "Librune"))
        }
    }

    func testBookAndClippingTitlesRemainUnchanged() {
        for name in ["Papyro", "Listral"] {
            let book = Excerpt(book: "id", source: name, quote: "sample")
            let imported = Excerpt(id: String(repeating: "a", count: 64), source: name, quote: "sample")
            for note in [book, imported] {
                XCTAssertEqual(note.displaySource, name)
                XCTAssertTrue(note.markdown.hasPrefix("## " + name))
            }
        }
    }
}
