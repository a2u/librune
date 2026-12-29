import XCTest

@testable import Librune

final class ConnectionTests: XCTestCase {
    @MainActor
    func testLibraryStatusUsesLiveConnectionAndHidesSerial() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let studio = try Studio(root: root, probe: { nil })
        let kindle = Kindle(name: "Kindle Paperwhite", disk: nil, serial: "example-private-id")
        studio.library.kindleID = kindle.id
        studio.library.kindleName = kindle.name
        XCTAssertEqual(studio.kindleConnection, .offline)
        studio.handlingDevice = true
        XCTAssertEqual(studio.kindleConnection, .connecting)
        studio.handlingDevice = false
        studio.candidate = kindle
        XCTAssertEqual(studio.kindleConnection, .connecting)
        studio.candidate = nil
        studio.device = kindle
        studio.handlingDevice = true
        XCTAssertEqual(studio.kindleConnection, .online)
        XCTAssertTrue(studio.kindleStatusDescription.contains(kindle.name))
        XCTAssertTrue(studio.kindleStatusDescription.contains("MTP"))
        XCTAssertFalse(studio.kindleStatusDescription.contains(kindle.serial))
        studio.handlingDevice = false
        studio.device = nil
        XCTAssertEqual(studio.kindleConnection, .offline)
        XCTAssertFalse(studio.kindleStatusDescription.contains("MTP"))
        for language in ["fr", "de", "ru", "uk"] {
            for state in [KindleConnection.online, .offline, .connecting] {
                XCTAssertNotEqual(word(state.rawValue, language), state.rawValue)
            }
        }
    }

    func testScanHandlesLibmtpDiagnosticsAndPairsOnlyBySerial() throws {
        func sample(_ serial: String) throws -> Kindle {
            try XCTUnwrap(Kindle.parseScan("Device 0\nLIBRUNE\t\(serial)\tKindle Paperwhite\n"))
        }
        let first = try sample("synthetic-one")
        XCTAssertEqual(first.mode, "MTP")
        XCTAssertEqual(first.name, "Kindle Paperwhite")
        XCTAssertEqual(first.id, try sample("synthetic-one").id)
        XCTAssertNotEqual(first.id, try sample("synthetic-two").id)
        XCTAssertThrowsError(try Kindle.parseScan("LIBRUNE\t\tKindle\n"))
        XCTAssertThrowsError(try Kindle.parseScan("Device 0\n"))
    }

    func testDiscoveryDistinguishesAbsenceFromAnInaccessibleDevice() throws {
        let offline = try Kindle.bridgeResult(status: 2, output: Data(), scanning: true)
        XCTAssertNil(try Kindle.parseScan(offline))
        XCTAssertThrowsError(try Kindle.bridgeResult(status: 2, output: Data(), scanning: false))
        for (code, key) in [
            (3, "Cannot read the documents folder. Unlock your Kindle and try again."),
            (8, "Cannot open the USB connection. Close other apps using your Kindle and try again."),
            (9, "Could not identify this Kindle. Reconnect it by USB and try again."),
        ] {
            XCTAssertThrowsError(try Kindle.bridgeResult(status: Int32(code), output: Data(), scanning: true)) {
                XCTAssertEqual($0.localizedDescription, L(key))
            }
            for language in ["fr", "de", "ru", "uk"] {
                XCTAssertNotEqual(word(key, language), key)
            }
        }
    }
}
