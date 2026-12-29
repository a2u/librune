import XCTest

@testable import Librune

final class EssentialTests: XCTestCase {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("librune-fixture-" + UUID().uuidString)
    let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent(".build/Examples/10.epub")
    var vault: Vault { Vault(root: root) }
    override func setUpWithError() throws { try vault.setup() }
    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: root.path) { try FileManager.default.removeItem(at: root) }
    }

    func testImportAndRead() throws {
        let hash = try Digest.file(fixture)
        let item = try vault.ingest(fixture)
        XCTAssertEqual(item.title, "Час світла")
        XCTAssertEqual(item.author, "Лія Степ")
        XCTAssertEqual(item.id, hash)
        XCTAssertEqual(try vault.ingest(fixture).id, hash)
        XCTAssertTrue(FileManager.default.fileExists(atPath: vault.jacket(item.id).path))
        let epub = try PackageBook(vault.file(item))
        XCTAssertEqual(epub.pages.count, 4)
        XCTAssertTrue(try Pages.html(book: epub, index: 0).contains("Небо над річкою ясне"))
        XCTAssertTrue(try vault.plainText(item).contains("Небо над річкою ясне"))
        XCTAssertEqual(try Digest.file(fixture), hash)
    }
    func testQueueIsPersistent() throws {
        var list = try vault.load()
        XCTAssertEqual(list.preferred, "kfx")
        let book = try vault.ingest(fixture)
        list.volumes = [book]
        list.kindleID = "unit"
        list.enqueue(book.id)
        list.enqueue(book.id)
        list.preferred = "azw3"
        try vault.save(list)
        var loaded = try vault.load()
        XCTAssertEqual(loaded.outbox, [Transfer(id: book.id, target: "unit")])
        XCTAssertEqual(loaded.preferred, "azw3")
        loaded.trash(book.id, true)
        XCTAssertTrue(loaded.outbox.isEmpty)
        loaded.trash(book.id, false)
        XCTAssertEqual(loaded.volumes, [book])
    }
    func testBothFormatsAndMockUSB() throws {
        var book = try vault.ingest(fixture)
        let original = try Digest.file(fixture)
        let mock = root.appendingPathComponent("documents")
        try FileManager.default.createDirectory(at: mock, withIntermediateDirectories: false)
        let device = Kindle(name: "Demo", disk: mock, serial: "test")
        book.title = "Океан / світло"
        for target in ["azw3", "kfx"] {
            let path = try vault.kindleCopy(book, format: target)
            XCTAssertEqual(path.pathExtension, target)
            XCTAssertEqual(try Engine.metadata(path).title, book.title)
            let first = try Digest.file(path)
            XCTAssertEqual(try Digest.file(vault.kindleCopy(book, format: target)), first)
            try device.send(path, book: book)
            try device.send(path, book: book)
            let copy = try XCTUnwrap(try device.list().first { $0.hasSuffix(target) })
            XCTAssertEqual(try Digest.file(mock.appendingPathComponent(copy)), first)
            try Data("existing".utf8).write(to: mock.appendingPathComponent(copy))
            XCTAssertThrowsError(try device.send(path, book: book))
            try Data("bad cache".utf8).write(to: path)
            let fixed = try vault.kindleCopy(book, format: target)
            XCTAssertEqual(try Engine.metadata(fixed).title, book.title)
        }
        XCTAssertEqual(try Digest.file(fixture), original)
        XCTAssertEqual(try Digest.file(vault.file(book)), original)
        XCTAssertEqual(try device.list().count, 2)
    }
    func testInvalidInputStopsConversion() throws {
        let fake = root.appendingPathComponent("wrong.epub")
        try Data("no".utf8).write(to: fake)
        let book = try vault.ingest(fake)
        XCTAssertThrowsError(try vault.kindleCopy(book, format: "kfx"))
        XCTAssertEqual(
            try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Conversions").path), [])
    }
    func testNotesAndBackup() throws {
        var list = CollectionFile()
        let book = try vault.ingest(fixture)
        list.volumes = [book]
        list.enqueue(book.id)
        let notes = "Час світла (Лія Степ)\r\n- Highlight 14\r\n\r\nВітер\r\n==========\r\n"
        list.ingestClippings(notes)
        list.ingestClippings(notes)
        XCTAssertEqual(list.notes.count, 1)
        XCTAssertEqual(list.notes.first?.book, book.id)
        XCTAssertTrue(list.notes[0].markdown.contains("> Вітер"))
        let archive = root.appendingPathComponent("safe.zip")
        try vault.backup(list, to: archive)
        let new = Vault(root: root.appendingPathComponent("restored"))
        try new.setup()
        let once = try new.restore(from: archive, into: CollectionFile())
        let restored = try new.restore(from: archive, into: once)
        XCTAssertEqual(restored.volumes, [book])
        XCTAssertEqual(restored.notes, list.notes)
        XCTAssertTrue(restored.outbox.isEmpty)
        XCTAssertEqual(try Digest.file(new.file(book)), book.id)
    }
    func testCatalog() throws {
        let source = Data(
            "<feed xmlns='http://www.w3.org/2005/Atom'><entry><title>Tests</title><link href='../demo.epub' type='application/epub+zip'/></entry><entry><link href='file:///Users/example' type='application/pdf'/></entry></feed>"
                .utf8)
        let list = try Discovery.listings(source, base: URL(string: "https://example.org/books/shelf.xml")!)
        XCTAssertEqual(list.map { $0.id.absoluteString }, ["https://example.org/demo.epub"])
        XCTAssertThrowsError(try Discovery.address("http://username@example.org"))
        XCTAssertThrowsError(try Discovery.address("https://user:pass@example.org"))
    }
    func testInvalidBackupID() throws {
        var list = CollectionFile()
        list.volumes = [Volume(id: "../escape", format: "pdf", title: "A")]
        XCTAssertThrowsError(try vault.decode(JSONEncoder().encode(list)))
    }
}

extension EssentialTests {
    func testReplacedCoverSurvivesReimportAndInvalidatesCache() throws {
        var item = try vault.ingest(fixture)
        let old = try vault.kindleCopy(item, format: "kfx")
        let other = try PackageBook(fixture.deletingLastPathComponent().appendingPathComponent("2.epub"))
        try vault.saveCover(other.archive.read("art.png"), for: item.id)
        item.customCover = true
        let image = try Data(contentsOf: vault.jacket(item.id))
        _ = try vault.ingest(fixture)
        XCTAssertEqual(try Data(contentsOf: vault.jacket(item.id)), image)
        let staging = vault.root.appendingPathComponent("staged.epub")
        try PackageBook(fixture).prepare(item, at: staging, replacement: image)
        let snapshot = try PackageBook(staging)
        let embedded = try snapshot.archive.read(XCTUnwrap(snapshot.cover))
        XCTAssertEqual(embedded, image)
        XCTAssertEqual(try snapshot.archive.read("c1.xhtml"), try PackageBook(fixture).archive.read("c1.xhtml"))
        let new = try vault.kindleCopy(item, format: "kfx")
        XCTAssertNotEqual(new, old)
        XCTAssertNotNil(try Engine.metadata(new).cover_image)
    }
    func testAllLanguageChoices() {
        for code in ["de", "fr", "ru", "uk"] {
            for label in [
                "Choose a language", "Library", "Add books", "Send to Kindle", "Search inside books", "Notebook",
                "Catalogs", "New note", "Move to trash", "Show in Finder",
            ] {
                XCTAssertFalse(word(label, code).isEmpty)
                XCTAssertNotEqual(word(label, code), label)
            }
        }
        XCTAssertEqual(word("Library", "en"), "Library")
    }
    @MainActor
    func testReconnectRequiresPairingAndUsesCurrentFormat() async throws {
        let mock = root.appendingPathComponent("documents")
        try FileManager.default.createDirectory(at: mock, withIntermediateDirectories: false)
        let device = Kindle(name: "Demo", disk: mock, serial: "unittest")
        let studio = try Studio(root: root, probe: { device })
        let book = try vault.ingest(fixture)
        studio.library.volumes = [book]
        studio.library.enqueue(book.id)
        func waitForDevice() async throws {
            for _ in 0..<600 where studio.handlingDevice { try await Task.sleep(for: .milliseconds(25)) }
            XCTAssertFalse(studio.handlingDevice)
        }
        studio.connect(.automatic)
        XCTAssertNil(studio.candidate)
        studio.connect(.refresh)
        try await waitForDevice()
        XCTAssertEqual(studio.candidate?.id, device.id)
        XCTAssertTrue(try device.list().isEmpty)
        studio.library.preferred = "kfx"
        studio.pair(device)
        try await waitForDevice()
        XCTAssertNil(studio.issue)
        XCTAssertTrue(try XCTUnwrap(device.list().first).hasSuffix(".kfx"))
        XCTAssertTrue(studio.library.outbox.isEmpty)
        XCTAssertNotNil(studio.library.volumes[0].sent)
        studio.device = nil
        studio.library.enqueue(book.id)
        studio.library.preferred = "azw3"
        studio.connect(.automatic)
        try await waitForDevice()
        XCTAssertTrue(try device.list().contains { $0.hasSuffix(".azw3") })
        XCTAssertTrue(studio.library.outbox.isEmpty)
        studio.device = nil
        studio.library.enqueue(book.id)
        studio.library.kindleID = "wrong"
        studio.connect(.refresh)
        try await waitForDevice()
        XCTAssertEqual(studio.library.outbox.count, 1)
        XCTAssertNil(studio.device)
    }
}
