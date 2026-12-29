import XCTest

@testable import Librune

@MainActor
final class ClippingsTests: XCTestCase {
    private func importNotes(_ studio: Studio) async throws {
        studio.connect(.importNotes)
        for _ in 0..<200 where studio.handlingDevice { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertFalse(studio.handlingDevice)
    }

    func testMissingEmptyInvalidAndRepeatedImportsKeepConnectionAndBooks() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let docs = root.appendingPathComponent("documents")
        let device = Kindle(name: "Kindle", disk: docs, serial: "notes-test")
        let studio = try Studio(root: root, probe: { device })
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: false)
        try Data("Book".utf8).write(to: docs.appendingPathComponent("Example.kfx"))
        let file = docs.appendingPathComponent("My Clippings.txt")
        studio.library.kindleID = device.id
        try await importNotes(studio)
        XCTAssertEqual(studio.device?.id, device.id)
        XCTAssertEqual(studio.kindleFiles, ["Example.kfx"])
        XCTAssertNil(studio.issue)
        XCTAssertEqual(studio.message, L("My Clippings.txt was not found on this Kindle."))
        try Data().write(to: file)
        try await importNotes(studio)
        XCTAssertEqual(studio.message, L("No new Kindle notes"))
        try Data([0xff, 0xfd]).write(to: file)
        try await importNotes(studio)
        XCTAssertEqual(studio.issue, L("Could not read My Clippings.txt."))
        XCTAssertEqual(studio.device?.id, device.id)
        studio.issue = nil
        try Data("Example\n- Highlight 1\n\nText\n==========\n".utf8).write(to: file)
        try await importNotes(studio)
        try await importNotes(studio)
        XCTAssertEqual(studio.message, L("No new Kindle notes"))
        XCTAssertEqual(studio.library.notes.count, 1)
        XCTAssertNil(studio.issue)
        XCTAssertEqual(studio.kindleFiles, ["Example.kfx"])
        XCTAssertEqual(studio.device?.id, device.id)
    }

    func testMissingMTPFileIsDistinctFromReadFailure() async {
        XCTAssertThrowsError(try Kindle.bridgeResult(status: 4, output: Data(), scanning: false)) {
            XCTAssertTrue($0 is Kindle.ClippingsError)
        }
        for code: Int32 in [2, 3, 10] {
            XCTAssertThrowsError(try Kindle.bridgeResult(status: code, output: Data(), scanning: false)) {
                XCTAssertFalse($0 is Kindle.ClippingsError)
            }
        }
    }

    func testActuallyDisconnected() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let studio = try Studio(root: root, probe: { nil })
        studio.device = Kindle(name: "Kindle", disk: nil, serial: "offline")
        studio.kindleFiles = ["Example.kfx"]
        try await importNotes(studio)
        XCTAssertNil(studio.device)
        XCTAssertTrue(studio.kindleFiles.isEmpty)
        XCTAssertEqual(studio.issue, L("Connect and unlock your Kindle"))
    }
}
