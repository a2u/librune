import XCTest

@testable import Librune

extension EssentialTests {
    @MainActor func testInspectorSelectionAndUnsavedChanges() async throws {
        let studio = try Studio(root: root, demo: true)
        let one = try vault.ingest(fixture)
        let two = try vault.ingest(fixture.deletingLastPathComponent().appendingPathComponent("2.epub"))
        studio.library.volumes = [one, two]
        studio.inspect(one)
        studio.inspect(two)
        XCTAssertEqual(studio.detail?.id, two.id)
        studio.detail?.book.author = "Edited author"
        studio.inspect(one)
        XCTAssertEqual(studio.detail?.id, two.id)
        XCTAssertNotNil(studio.pendingDetail)
        studio.pendingDetail = nil
        XCTAssertEqual(studio.detail?.book.author, "Edited author")
        studio.inspect(nil)
        studio.resolveDetail(try XCTUnwrap(studio.pendingDetail), save: false)
        XCTAssertNil(studio.detail)
        XCTAssertEqual(studio.library.volumes[1].author, two.author)

        studio.inspect(one)
        studio.detail?.book.title = "Updated title"
        studio.detail?.book.tags = "Night, Travel"
        studio.mutate(one.id) {
            $0.favorite = true
            $0.sent = .now
            $0.position = 2
        }
        studio.inspect(two)
        studio.resolveDetail(try XCTUnwrap(studio.pendingDetail), save: true)
        XCTAssertEqual(studio.detail?.id, two.id)
        let reloaded = try vault.load().volumes[0]
        XCTAssertEqual(reloaded.title, "Updated title")
        XCTAssertEqual(reloaded.tags, "Night, Travel")
        XCTAssertTrue(reloaded.favorite)
        XCTAssertNotNil(reloaded.sent)
        XCTAssertEqual(reloaded.position, 2)
        XCTAssertEqual(try Digest.file(vault.file(one)), one.id)
    }

    @MainActor func testInspectorCoverFailureKeepsDraftAndOriginal() async throws {
        let studio = try Studio(root: root, demo: true)
        let one = try vault.ingest(fixture)
        let previous = try Data(contentsOf: vault.jacket(one.id))
        studio.library.volumes = [one]
        studio.inspect(one)
        studio.detail?.replacement = Data("invalid".utf8)
        studio.detail?.book.genre = "Science"
        studio.inspect(nil)
        studio.resolveDetail(try XCTUnwrap(studio.pendingDetail), save: true)
        XCTAssertNotNil(studio.issue)
        XCTAssertTrue(studio.detail?.changed == true)
        XCTAssertEqual(studio.library.volumes[0].genre, one.genre)
        XCTAssertEqual(try Data(contentsOf: vault.jacket(one.id)), previous)
        let other = try PackageBook(fixture.deletingLastPathComponent().appendingPathComponent("2.epub"))
        studio.detail?.replacement = try other.archive.read("art.png")
        XCTAssertTrue(studio.saveDetail())
        XCTAssertFalse(try XCTUnwrap(studio.detail).changed)
        XCTAssertTrue(studio.library.volumes[0].customCover == true)
        XCTAssertNotEqual(try Data(contentsOf: vault.jacket(one.id)), previous)
        XCTAssertEqual(try Digest.file(vault.file(one)), one.id)
        studio.requestDetail(.trash)
        XCTAssertNil(studio.detail)
        XCTAssertTrue(studio.library.volumes[0].archived)
    }
}
