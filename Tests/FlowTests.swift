import XCTest

@testable import Librune

@MainActor
final class FlowTests: XCTestCase {
    func testSwatchesAndSearch() async {
        let entries = colors.indices.map {
            Excerpt(source: "Source", quote: "A phrase", comment: "Idea", topic: "Blue", color: $0)
        }
        XCTAssertEqual(entries.count, 5)
        for i in colors.indices {
            XCTAssertEqual(entries.filter { $0.matches(shade: i, query: "  idea  ") }.map(\.color), [i])
        }
        XCTAssertTrue(entries.allSatisfy { $0.matches(shade: -1, query: "blue") })
        XCTAssertFalse(entries.contains { $0.matches(shade: 1, query: "missing") })
    }

    func testOneClickOfflineAndReconnection() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let studio = try Studio(root: root, probe: { nil })
        let sample = root.appendingPathComponent("sample.txt")
        try Data("Synthetic text.".utf8).write(to: sample)
        let book = try studio.vault.ingest(sample)
        studio.library.volumes = [book]
        studio.send([book, book])
        try await wait(studio)
        XCTAssertTrue(studio.desk == .library)
        XCTAssertNil(studio.issue)
        XCTAssertNil(studio.candidate)
        XCTAssertEqual(studio.library.outbox.map(\.id), [book.id])
        studio.shelf = .waiting
        XCTAssertEqual(studio.selected.map(\.id), [book.id])
        studio.shelf = .delivered
        XCTAssertTrue(studio.selected.isEmpty)

        let docs = root.appendingPathComponent("documents")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: false)
        let device = Kindle(name: "Demo", disk: docs, serial: "one-click")
        let connected = try Studio(root: root, probe: { device })
        connected.send([book])
        try await wait(connected)
        XCTAssertEqual(connected.candidate?.id, device.id)
        XCTAssertTrue(try device.list().isEmpty)
        connected.pair(device)
        try await wait(connected)
        XCTAssertTrue(connected.desk == .library)
        XCTAssertTrue(connected.onKindle(book.id))
        XCTAssertEqual(try device.list().count, 1)
        XCTAssertTrue(connected.library.outbox.isEmpty)
        connected.shelf = .delivered
        XCTAssertEqual(connected.selected.map(\.id), [book.id])
        connected.device = nil
        XCTAssertFalse(connected.onKindle(book.id))
        XCTAssertEqual(connected.selected.map(\.id), [book.id])
        let paired = try Studio(root: root, probe: { device })
        paired.library.automatic = false
        paired.send([book])
        try await wait(paired)
        XCTAssertTrue(paired.onKindle(book.id))
        XCTAssertNil(paired.issue)
        XCTAssertEqual(try device.list().count, 1)
    }
    private func wait(_ studio: Studio) async throws {
        for _ in 0..<300 where studio.handlingDevice { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertFalse(studio.handlingDevice)
    }

    func testDeviceMatchingAndHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try Studio(root: root, demo: true)
        let book = Volume(id: String(repeating: "a", count: 64), format: "epub", title: "Same title")
        let other = Volume(id: "aaaaaaaa" + String(repeating: "b", count: 56), format: "epub", title: "Same title")
        model.library.volumes = [book]
        model.device = Kindle(name: "Demo", disk: nil, serial: "sample")
        model.kindleFiles = ["Same title.kfx", "Same title-11111111.azw3"]
        XCTAssertFalse(model.onKindle(book.id))
        model.kindleFiles = ["Previous title-aaaaaaaa.azw3"]
        XCTAssertTrue(model.onKindle(book.id))
        model.library.volumes.append(other)
        model.kindleFiles = ["Same title-aaaaaaaa.kfx"]
        XCTAssertFalse(model.onKindle(book.id))
        XCTAssertFalse(model.onKindle(other.id))
    }
    func testCatalogBackRestoresFilter() async throws {
        let browser = CatalogBrowser()
        let root = try XCTUnwrap(URL(string: "https://example.org/catalog"))
        let item = Listing(
            title: "Rivière", author: "Adèle", destination: root.appendingPathComponent("1"), format: "epub")
        browser.pages = [CatalogPage(url: root, title: "Books", items: [item])]
        browser.query = "  adele  "
        XCTAssertEqual(browser.current?.visible.count, 1)
        browser.query = "unknown"
        XCTAssertTrue(browser.current!.visible.isEmpty)
        browser.query = "rivière"
        browser.pages.append(CatalogPage(url: item.destination, title: "New"))
        XCTAssertEqual(browser.query, "")
        browser.back(to: 1)
        XCTAssertEqual(browser.query, "rivière")
        XCTAssertEqual(browser.current?.visible.first?.title, item.title)
        browser.back(to: 0)
        XCTAssertNil(browser.current)
    }
}
