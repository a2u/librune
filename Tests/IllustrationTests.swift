import XCTest
import ZIPFoundation

@testable import Librune

extension EssentialTests {
    private func illustrated(complex: Bool = false) throws -> URL {
        // Two 8x8, palette-indexed stripes. The second PNG has a tRNS chunk.
        let stripes = try XCTUnwrap(
            Data(
                base64Encoded:
                    "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAMAAADz0U65AAAABlBMVEUAjAAAAP/8cwvRAAAADklEQVR4nGNgYIRCyhgABLgAIdmZRHUAAAAASUVORK5CYII="
            ))
        let clear = try XCTUnwrap(
            Data(
                base64Encoded:
                    "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAMAAADz0U65AAAABlBMVEUAjAAAAP/8cwvRAAAAAnRSTlP/AOW3MEoAAAAOSURBVHicY2BghELKGAAEuAAh2ZlEdQAAAABJRU5ErkJggg=="
            ))
        let source = try PackageBook(fixture)
        let url = root.appendingPathComponent("illustrated.epub")
        let zip = try Archive(url: url, accessMode: .create)
        for name in ["mimetype", "META-INF/container.xml", "art.png", "c3.xhtml", "c4.xhtml"] {
            try zip.put(name, source.archive.read(name))
        }
        let items = """
            <item id="a" href="img/stripe.png" media-type="image/png"/>
            <item id="b" href="img/clear.png" media-type="image/png"/>
            <item id="c" href="img/bg.png" media-type="image/png"/>
            <item id="s" href="style.css" media-type="text/css"/>
            """
        let opf = String(decoding: try source.archive.read("main.opf"), as: UTF8.self)
        try zip.put("main.opf", Data(opf.replacingOccurrences(of: "</manifest>", with: items + "</manifest>").utf8))
        try zip.put("img/stripe.png", stripes)
        try zip.put("img/clear.png", clear)
        try zip.put("img/bg.png", stripes)
        try zip.put("style.css", Data("body {background-image:url('img/bg.png')}".utf8))
        let shape = complex ? "<s:circle r='5'/>" : ""
        let first = """
            <html xmlns="http://www.w3.org/1999/xhtml"><head><title/></head><body>
            <s:svg xmlns:s="http://www.w3.org/2000/svg" viewBox="0 0 8 8" id="start">
            <t:image xmlns:t="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
                width="8" height="8" xlink:href="art.png"/>\(shape)</s:svg></body></html>
            """
        let second = """
            <html xmlns="http://www.w3.org/1999/xhtml"><head><title/></head><body>
            <p>Один  &amp; два — 三</p><img src="img/stripe.png"/><img src="img/clear.png"/>
            <img src="img/bg.png"/><img src="./img/stripe.png"/></body></html>
            """
        try zip.put("c1.xhtml", Data(first.utf8))
        try zip.put("c2.xhtml", Data(second.utf8))
        return url
    }

    func testKindleImageCompatibilityIsLimitedToStaging() throws {
        let input = try illustrated()
        let id = try Digest.file(input)
        let book = try vault.ingest(input)
        let before = try PackageBook(input)
        let staged = root.appendingPathComponent("prepared.epub")
        try before.prepare(book, at: staged)
        let result = try PackageBook(staged)
        let front = try PackageBook.document(result.archive.read("c1.xhtml"))
        XCTAssertEqual(try front.nodes(forXPath: "//*[local-name()='svg']").count, 0)
        XCTAssertEqual(
            try front.nodes(forXPath: "//*[local-name()='img' and @id='start']/@src").first?.stringValue, "art.png")
        let chapter = try PackageBook.document(result.archive.read("c2.xhtml"))
        XCTAssertEqual(try chapter.nodes(forXPath: "//*[local-name()='p']").first?.stringValue, "Один  & два — 三")
        XCTAssertEqual(
            try chapter.nodes(forXPath: "//*[local-name()='img' and contains(@src,'stripe.png.jpg')]").count, 2)
        XCTAssertTrue(try result.archive.read("img/stripe.png.jpg").starts(with: [255, 216, 255]))
        XCTAssertNil(result.archive["img/stripe.png"])
        XCTAssertEqual(
            try result.xml.nodes(forXPath: "//*[@id='a' and @media-type='image/jpeg']/@href").first?.stringValue,
            "img/stripe.png.jpg")
        for path in ["img/clear.png", "img/bg.png", "art.png", "style.css", "c3.xhtml"] {
            XCTAssertEqual(try before.archive.read(path), try result.archive.read(path))
        }
        XCTAssertEqual(try Digest.file(input), id)
        XCTAssertEqual(try Digest.file(vault.file(book)), id)
    }

    func testComplexCoverStaysIntact() throws {
        let input = try illustrated(complex: true)
        let before = try PackageBook(input)
        let staged = root.appendingPathComponent("prepared.epub")
        try before.prepare(vault.ingest(input), at: staged)
        XCTAssertEqual(try before.archive.read("c1.xhtml"), try PackageBook(staged).archive.read("c1.xhtml"))
    }

    func testIllustratedSendIgnoresOldCacheInBothFormats() throws {
        let book = try vault.ingest(illustrated())
        for format in ["azw3", "kfx"] {
            let fields = [book.id, book.title, book.author, book.language, book.publisher, "", format, "43-v2"]
            let old = root.appendingPathComponent("Conversions").appendingPathComponent(
                Digest.bytes(Data(fields.joined(separator: "\u{1f}").utf8)) + "." + format)
            let data = Data("old".utf8)
            try data.write(to: old)
            try Digest.bytes(data).write(to: old.appendingPathExtension("sha256"), atomically: true, encoding: .utf8)
            let new = try vault.kindleCopy(book, format: format)
            XCTAssertNotEqual(old, new)
            let info = try Engine.metadata(new)
            XCTAssertEqual(info.title, book.title)
            XCTAssertNotNil(info.cover_image)
            XCTAssertNotNil(try Data(contentsOf: new).range(of: Data([255, 216, 255])))
        }
    }
}
