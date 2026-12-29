import XCTest

@testable import Librune

final class InventoryTests: XCTestCase {
    func testListFiltersAndNestedFilesMatchOverBothTransports() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let docs = root.appendingPathComponent("documents")
        let fm = FileManager.default
        defer { try? fm.removeItem(at: root) }
        let paths = [
            "My Clippings.txt", "Example.kfx", "folder/book.PDF", "Downloads/Items01/Dictionary.azw",
            "Example.sdr/part.kfx", ".index/cache.txt", "Test.kfx.part", "Books/Example.kfx",
            "sidecar.SDR/part.azw", "Notes.txt", "audio.mp3", "Shared/Manual.prc",
        ]
        for path in paths {
            let item = docs.appendingPathComponent(path)
            try fm.createDirectory(at: item.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: item)
        }
        try fm.createSymbolicLink(at: docs.appendingPathComponent("link"), withDestinationURL: root)
        try fm.createSymbolicLink(
            at: docs.appendingPathComponent("linked.pdf"),
            withDestinationURL: docs.appendingPathComponent("Example.kfx"))
        let device = Kindle(name: "Test", disk: docs, serial: "test")
        let expected = [
            "Example.kfx", "folder/book.PDF", "Downloads/Items01/Dictionary.azw", "Books/Example.kfx", "Notes.txt",
            "Shared/Manual.prc",
        ]
        let files = try device.list()
        XCTAssertEqual(Set(files), Set(expected))
        let mtp =
            "libmtp warning.kfx\n" + paths.map { "BOOK\t" + $0 }.joined(separator: "\n")
            + "\nBOOK\t../bad.kfx\nBOOK\tExample.kfx\n"
        XCTAssertEqual(Kindle.listedPaths(mtp), files)
    }

    @MainActor func testDeviceInventorySearchAndActualFormats() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let studio = try Studio(root: root, demo: true)
        var book = Volume(id: String(repeating: "a", count: 64), format: "epub", title: "Test Title")
        book.author = "Author"
        studio.library.volumes = [book]
        studio.device = Kindle(name: "Test", disk: nil, serial: "test")
        studio.kindleFiles = ["Book-aaaaaaaa.azw3", "Collection/Book-AAAAAAAA.KFX", "External.azw"]
        XCTAssertEqual(studio.kindleFormats(book.id), ["AZW3", "KFX"])
        XCTAssertTrue(
            studio.inventory.contains { $0.matches("collection") && $0.matches("author") && $0.matches("test title") })
        XCTAssertTrue(studio.inventory.contains { $0.title == "External" && $0.volumeID == nil })
        studio.kindleFiles = ["Book-aaaaaaaa.azw3"]
        XCTAssertEqual(studio.library.preferred, "kfx")
        XCTAssertEqual(studio.kindleFormats(book.id), ["AZW3"])
        studio.device = nil
        XCTAssertTrue(studio.kindleFormats(book.id).isEmpty)
    }

    @MainActor func testBrowseNeverFlushesQueue() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let docs = root.appendingPathComponent("documents")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        let device = Kindle(name: "Test", disk: docs, serial: "test")
        let studio = try Studio(root: root, probe: { device })
        let input = root.appendingPathComponent("sample.txt")
        try Data("Sample".utf8).write(to: input)
        let book = try studio.vault.ingest(input)
        studio.library.volumes = [book]
        studio.library.kindleID = device.id
        studio.library.enqueue(book.id)
        studio.connect(.browse)
        for _ in 0..<200 where studio.handlingDevice { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(studio.device?.id, device.id)
        XCTAssertTrue(try device.list().isEmpty)
        XCTAssertEqual(studio.library.outbox.count, 1)
    }
}
