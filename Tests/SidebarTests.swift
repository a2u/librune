import XCTest

@testable import Librune

@MainActor final class SidebarTests: XCTestCase {
    func testCountsTrackVisibleBooksAndQueue() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let studio = try Studio(root: root, demo: true)
        let first = Volume(
            id: String(repeating: "a", count: 64), format: "epub", title: "River", author: "A", favorite: true,
            opened: .now, sent: .now)
        let second = Volume(
            id: String(repeating: "b", count: 64), format: "pdf", title: "Desert", author: "B",
            created: Date(timeIntervalSinceNow: -35 * 86400))
        let archived = Volume(
            id: String(repeating: "c", count: 64), format: "epub", title: "River II", author: "A", favorite: true,
            archived: true, sent: .now)
        studio.library.volumes = [first, second, archived]
        studio.library.enqueue(second.id)
        XCTAssertEqual(
            studio.libraryResults.counts,
            [.all: 2, .favorites: 1, .reading: 1, .recent: 1, .delivered: 1, .waiting: 1, .archived: 1])
        for term in ["", "river", "desert", "absent"] {
            studio.search = term
            let counts = studio.libraryResults.counts
            for shelf in Shelf.allCases {
                studio.shelf = shelf
                XCTAssertEqual(counts[shelf, default: 0], studio.selected.count)
            }
        }
        studio.search = ""
        studio.library.trash(second.id, true)
        XCTAssertEqual(studio.libraryResults.counts[.archived], 2)
        XCTAssertEqual(studio.libraryResults.counts[.waiting, default: 0], 0)
    }

    func testCategoriesIntersectAndAlternativesStayAvailable() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let studio = try Studio(root: root, demo: true)
        let a = Volume(
            id: String(repeating: "a", count: 64), format: "epub", title: "First", author: "A", series: "Map",
            genre: "Travel", tags: "sea, sea, travel")
        let b = Volume(
            id: String(repeating: "b", count: 64), format: "pdf", title: "Second", author: "B", series: "Map",
            genre: "Travel", tags: "sea")
        studio.library.volumes = [a, b]
        studio.writer = "A"
        studio.genre = "Travel"
        studio.tag = "sea"
        XCTAssertEqual(studio.selected.map(\.title), ["First"])
        XCTAssertEqual(studio.libraryResults.categories[.author], ["A": 1, "B": 1])
        XCTAssertEqual(studio.libraryResults.categories[.tag], ["sea": 1, "travel": 1])
        XCTAssertEqual(studio.libraryResults.categories[.format], ["epub": 1])
        studio.writer = "B"
        XCTAssertEqual(studio.selected.map(\.title), ["Second"])
        studio.resetFilters()
        XCTAssertEqual(studio.libraryResults.categories[.series], ["Map": 2])
        XCTAssertEqual(studio.libraryResults.categories[.tag], ["sea": 2, "travel": 1])
    }
}
