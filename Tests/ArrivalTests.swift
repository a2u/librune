import XCTest

@testable import Librune

@MainActor
final class ArrivalTests: XCTestCase {
    private func wait(until done: () -> Bool) async throws {
        for _ in 0..<200 where !done() { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(done())
    }

    private func fixture(_ root: URL) throws -> (Studio, Kindle) {
        let kindle = Kindle(name: "Kindle", disk: root.appendingPathComponent("documents"), serial: "test-device")
        let studio = try Studio(root: root, probe: { kindle })
        try FileManager.default.createDirectory(at: XCTUnwrap(kindle.disk), withIntermediateDirectories: false)
        let input = root.appendingPathComponent("example.txt")
        try Data("Sample".utf8).write(to: input)
        let book = try studio.vault.ingest(input)
        studio.library.volumes = [book]
        studio.library.enqueue(book.id)
        return (studio, kindle)
    }

    func testOfferOnceUntilUnplugAndNeverSendBeforeConsent() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let (studio, kindle) = try fixture(root)
        studio.usbChanged([1], delays: [.zero, .milliseconds(30)])
        try await wait { studio.candidate != nil }
        XCTAssertEqual(studio.candidate?.id, kindle.id)
        XCTAssertTrue(studio.pairingWillSend)
        XCTAssertNil(studio.library.kindleID)
        XCTAssertNil(studio.device)
        studio.candidate = nil
        studio.usbChanged([1], delays: [.zero])
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(studio.candidate)
        XCTAssertEqual(studio.library.outbox.count, 1)
        XCTAssertTrue(try kindle.list().isEmpty)
        studio.usbChanged([])
        studio.usbChanged([2], delays: [.zero])
        try await wait { studio.candidate != nil }
        studio.usbChanged([])
        XCTAssertNil(studio.candidate)
        XCTAssertNil(studio.library.kindleID)
    }

    func testDisabledAutoSendAllowsConnectionWithoutTransferring() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let (studio, kindle) = try fixture(root)
        studio.library.automatic = false
        studio.usbChanged([1], delays: [.zero])
        try await wait { studio.candidate != nil }
        XCTAssertFalse(studio.pairingWillSend)
        studio.pair(kindle)
        try await wait { !studio.handlingDevice }
        XCTAssertEqual(studio.library.kindleID, kindle.id)
        XCTAssertEqual(studio.device?.id, kindle.id)
        XCTAssertTrue(try kindle.list().isEmpty)
        XCTAssertEqual(studio.library.outbox.count, 1)
        studio.usbChanged([])
        XCTAssertNil(studio.device)
        studio.usbChanged([2], delays: [.zero])
        try await wait { studio.device?.id == kindle.id && !studio.handlingDevice }
        XCTAssertNil(studio.candidate)
        XCTAssertEqual(studio.library.outbox.count, 1)
        XCTAssertTrue(try kindle.list().isEmpty)
    }

    func testPairedQueueAndEmptyReconnect() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let (studio, kindle) = try fixture(root)
        studio.library.kindleID = kindle.id
        studio.usbChanged([1], delays: [.zero])
        try await wait { studio.library.outbox.isEmpty && !studio.handlingDevice }
        XCTAssertNil(studio.candidate)
        XCTAssertEqual(studio.device?.id, kindle.id)
        XCTAssertEqual(try kindle.list().count, 1)
        studio.usbChanged([])
        XCTAssertNil(studio.device)
        XCTAssertTrue(studio.kindleFiles.isEmpty)
        studio.usbChanged([2], delays: [.zero])
        try await wait { studio.device?.id == kindle.id && !studio.handlingDevice }
        XCTAssertNil(studio.candidate)
        XCTAssertEqual(studio.kindleFiles, try kindle.list())
        XCTAssertTrue(studio.onKindle(studio.library.volumes[0].id))
    }

    func testSavedPairingReconnectsAtLaunchWithoutQueueOrAutoSend() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let (original, kindle) = try fixture(root)
        original.library.automatic = false
        original.library.outbox = []
        original.connect(.discover)
        try await wait { original.candidate != nil }
        original.pair(kindle)
        try await wait { !original.handlingDevice }
        let reopened = try Studio(root: root, probe: { kindle })
        try Data("Sample".utf8).write(to: XCTUnwrap(kindle.disk).appendingPathComponent("Example.kfx"))
        reopened.usbChanged([1], delays: [.zero])
        try await wait { reopened.device?.id == kindle.id && !reopened.handlingDevice }
        XCTAssertEqual(reopened.kindleFiles, ["Example.kfx"])
        XCTAssertNil(reopened.candidate)
        XCTAssertNil(reopened.issue)
        XCTAssertFalse(reopened.library.automatic)
    }

    func testDifferentSerialNeverReceivesQueuedBooksOnDiscovery() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let (studio, kindle) = try fixture(root)
        studio.library.kindleID = "another-device"
        studio.library.kindleName = kindle.name
        studio.connect(.discover)
        try await wait { !studio.handlingDevice }
        XCTAssertNil(studio.candidate)
        XCTAssertNil(studio.device)
        XCTAssertNil(studio.issue)
        XCTAssertEqual(studio.library.kindleID, "another-device")
        XCTAssertEqual(studio.library.outbox.count, 1)
        XCTAssertTrue(try kindle.list().isEmpty)
    }

    func testMismatchedConfirmationAndUnplugDuringScan() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let (studio, kindle) = try fixture(root)
        studio.usbChanged([1], delays: [.zero])
        try await wait { studio.candidate != nil }
        studio.pair(Kindle(name: "Kindle", disk: kindle.disk, serial: "other"))
        try await wait { !studio.handlingDevice }
        XCTAssertNil(studio.library.kindleID)
        XCTAssertNotNil(studio.issue)
        XCTAssertTrue(try kindle.list().isEmpty)
        studio.issue = nil
        studio.connect(.discover)
        studio.usbChanged([])
        try await wait { !studio.handlingDevice }
        XCTAssertNil(studio.candidate)
        XCTAssertNil(studio.device)
        XCTAssertNil(studio.issue)
    }
}
