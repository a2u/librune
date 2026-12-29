import PDFKit
import XCTest

@testable import Librune

#if canImport(FoundationModels)
    import FoundationModels
#endif

extension EssentialTests {
    func testTagInputIsBoundedAndReadOnly() throws {
        let volume = try vault.ingest(fixture)
        let url = vault.file(volume)
        let excerpt = try BookTags.sample(url)
        XCTAssertTrue(excerpt.contains("Небо над річкою ясне"))
        XCTAssertTrue(BookTags.prompt(volume, excerpt: excerpt).contains(volume.title))
        XCTAssertEqual(try Digest.file(url), volume.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: vault.text(volume.id).path))
        let txt = root.appendingPathComponent("sample.txt")
        try String(repeating: "тест ", count: 10000).write(to: txt, atomically: true, encoding: .utf8)
        XCTAssertEqual(try BookTags.sample(txt).count, 1400)
        let pdf = root.appendingPathComponent("sample.pdf")
        var box = CGRect(x: 0, y: 0, width: 300, height: 300)
        let context = try XCTUnwrap(CGContext(pdf as CFURL, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: "Book about whales"))
        context.textPosition = CGPoint(x: 30, y: 130)
        CTLineDraw(line, context)
        context.endPDFPage()
        context.closePDF()
        XCTAssertTrue(try BookTags.sample(pdf).contains("whales"))
        XCTAssertEqual(try BookTags.sample(root.appendingPathComponent("unknown.kfx")), "")
    }

    @MainActor func testSuggestedTagsAreOptInAndDoNotDuplicate() throws {
        let studio = try Studio(root: root, demo: true)
        var volume = try vault.ingest(fixture)
        volume.tags = "Ocean, Travel"
        studio.library.volumes = [volume]
        studio.inspect(volume)
        let draft = try XCTUnwrap(studio.detail)
        let tags = BookTags.newTags(
            [
                "ocean", "  ", " two, tags", "Sailing ", "sailing", "A\nB", "Sea", "Ships",
                "X", "Y",
            ], for: draft.book)
        XCTAssertEqual(tags, ["Sailing", "Sea", "Ships", "X"])
        XCTAssertFalse(draft.changed)
        draft.book.tags = (draft.book.tokens + [tags[0]]).joined(separator: ", ")
        XCTAssertEqual(BookTags.newTags(tags, for: draft.book), ["Sea", "Ships", "X"])
        XCTAssertEqual(studio.library.volumes[0], volume)
        draft.reset(to: volume)
        XCTAssertFalse(draft.changed)
        draft.book.tags = (draft.book.tokens + [tags[1]]).joined(separator: ", ")
        XCTAssertTrue(studio.saveDetail())
        XCTAssertEqual(try vault.load().volumes.first?.tags, "Ocean, Travel, Sea")
        XCTAssertEqual(try Digest.file(vault.file(volume)), volume.id)
    }

    func testLocalModelWithSyntheticBook() async throws {
        #if canImport(FoundationModels)
            if #available(macOS 26, *) {
                let item = Volume(id: "example", format: "txt", title: "Ocean Wildlife")
                let url = vault.file(item)
                try "Migrating whales navigate across the Pacific, feeding on krill and raising calves."
                    .write(to: url, atomically: true, encoding: .utf8)
                let available =
                    SystemLanguageModel.default.isAvailable && SystemLanguageModel(useCase: .contentTagging).isAvailable
                do {
                    let tags = try await BookTags.suggest(item, file: url, language: "en")
                    XCTAssertFalse(tags.isEmpty)
                    XCTAssertLessThanOrEqual(tags.count, 4)
                } catch {
                    if available { throw error }
                    XCTAssertTrue(
                        [
                            "The Apple model is not ready. Try again later.",
                            "Apple Intelligence is unavailable on this Mac.",
                            "Turn on Apple Intelligence in System Settings.",
                        ].map(L).contains(error.localizedDescription))
                    print("Verified local unavailability: \(error.localizedDescription)")
                }
            }
        #endif
    }
}
