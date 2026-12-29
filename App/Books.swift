import AppKit
import ImageIO
import PDFKit
import ZIPFoundation

enum Engine {
    static var tool: URL {
        if Bundle.main.bundleURL.pathExtension == "app" {
            return Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/boko")
        }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
            ".build/engine/boko")
    }
    static func run(_ args: [String]) throws -> Data {
        guard FileManager.default.isExecutableFile(atPath: tool.path) else { throw Failure(L("Converter unavailable")) }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: temp) }
        let output = temp.appendingPathComponent("stdout")
        let log = temp.appendingPathComponent("stderr")
        try Data().write(to: output)
        try Data().write(to: log)
        let proc = Process()
        proc.executableURL = tool
        proc.arguments = args
        proc.currentDirectoryURL = temp
        proc.standardOutput = try FileHandle(forWritingTo: output)
        proc.standardError = try FileHandle(forWritingTo: log)
        let stop = DispatchWorkItem { if proc.isRunning { proc.terminate() } }
        try proc.run()
        DispatchQueue.global().asyncAfter(deadline: .now() + 120, execute: stop)
        proc.waitUntilExit()
        stop.cancel()
        guard proc.terminationStatus == 0 else {
            let tail = String(decoding: (try Data(contentsOf: log)).suffix(320), as: UTF8.self)
            throw Failure(L("Conversion failed") + "\n" + tail)
        }
        return try Data(contentsOf: output)
    }

    struct Info: Decodable {
        struct Meta: Decodable {
            let title: String, authors: [String], language: String, identifier: String
            let subjects: [String]?, publisher: String?, cover_image: String?
            struct Series: Decodable { let name: String }
            let collection: Series?
        }
        let metadata: Meta
    }
    static func metadata(_ url: URL) throws -> Info.Meta {
        try JSONDecoder().decode(Info.self, from: run(["info", "--json", url.path])).metadata
    }
}

struct PackageBook {
    let archive: Archive
    let package: String
    let xml: XMLDocument
    let pages: [String]
    let cover: String?

    static func document(_ data: Data) throws -> XMLDocument {
        guard data.count <= 12_000_000,
            !String(decoding: data, as: UTF8.self).localizedCaseInsensitiveContains("<!ENTITY")
        else { throw Failure(L("Cannot read this file")) }
        return try XMLDocument(data: data, options: [.nodeLoadExternalEntitiesNever, .nodePreserveWhitespace])
    }
    static func path(_ ref: String, relativeTo base: String) -> String {
        let path = ref.components(separatedBy: "#")[0]
        let folder = (base as NSString).deletingLastPathComponent
        return URL(fileURLWithPath: "/" + folder).appendingPathComponent(path.removingPercentEncoding ?? path)
            .standardizedFileURL.path.dropFirst().description
    }
    init(_ url: URL) throws {
        let zip = try Archive(url: url, accessMode: .read)
        let container = try Self.document(zip.read("META-INF/container.xml", max: 1_000_000))
        guard let opf = try container.nodes(forXPath: "//*[local-name()='rootfile']/@full-path").first?.stringValue
        else { throw Failure(L("Cannot read this file")) }
        let doc = try Self.document(zip.read(opf))
        var files: [String: String] = [:]
        var image: String?
        let coverID = try doc.nodes(forXPath: "//*[local-name()='meta' and @name='cover']/@content").first?.stringValue
        for case let e as XMLElement in try doc.nodes(forXPath: "//*[local-name()='manifest']/*[local-name()='item']") {
            guard let id = e.attribute(forName: "id")?.stringValue, let href = e.attribute(forName: "href")?.stringValue
            else { continue }
            let path = Self.path(href, relativeTo: opf)
            files[id] = path
            if id == coverID || e.attribute(forName: "properties")?.stringValue?.contains("cover-image") == true {
                image = path
            }
        }
        let order = try doc.nodes(forXPath: "//*[local-name()='spine']/*[local-name()='itemref']/@idref")
        let chapters = order.compactMap { files[$0.stringValue ?? ""] }
        guard !chapters.isEmpty else { throw Failure(L("Cannot read this file")) }
        if image == nil, let first = chapters.first, let page = try? Self.document(zip.read(first)) {
            let nodes = try? page.nodes(
                forXPath:
                    "//*[local-name()='img' or local-name()='image']/@*[local-name()='src' or local-name()='href']")
            if let ref = nodes?.first?.stringValue { image = Self.path(ref, relativeTo: first) }
        }
        self.archive = zip
        self.xml = doc
        self.pages = chapters
        self.package = opf
        self.cover = image
    }

    // Edit only the staging copy used by the local Kindle converter.
    func prepare(_ item: Volume, at target: URL, replacement: Data? = nil) throws {
        let metadata = "//*[local-name()='metadata']"
        for (field, value) in [
            ("title", item.title), ("creator", item.author), ("publisher", item.publisher), ("language", item.language),
        ] where !value.isEmpty {
            let nodes = try xml.nodes(forXPath: metadata + "/*[local-name()='\(field)']")
            if let first = nodes.first, nodes.count == 1 { first.stringValue = value }
        }
        var artwork: String?
        if replacement != nil {
            guard let manifest = try xml.nodes(forXPath: "//*[local-name()='manifest']").first as? XMLElement else {
                throw Failure(L("Conversion failed"))
            }
            let identifier = "jacket-" + UUID().uuidString.lowercased()
            let leaf = identifier + ".jpg"
            artwork = Self.path(leaf, relativeTo: package)
            for case let node as XMLElement in manifest.children ?? [] {
                if let p = node.attribute(forName: "properties"), let current = p.stringValue {
                    p.stringValue = current.split(separator: " ").filter { $0 != "cover-image" }.joined(separator: " ")
                }
            }
            for node in try xml.nodes(forXPath: metadata + "/*[local-name()='meta' and @name='cover']/@content") {
                node.stringValue = identifier
            }
            let added = XMLElement(name: "item")
            for (key, value) in [
                ("id", identifier), ("href", leaf), ("media-type", "image/jpeg"), ("properties", "cover-image"),
            ] {
                if let attr = XMLNode.attribute(withName: key, stringValue: value) as? XMLNode {
                    added.addAttribute(attr)
                }
            }
            manifest.addChild(added)
        } else if let cover {
            for case let node as XMLElement in try xml.nodes(
                forXPath: "//*[local-name()='manifest']/*[local-name()='item']")
            {
                guard let href = node.attribute(forName: "href")?.stringValue,
                    Self.path(href, relativeTo: package) == cover
                else { continue }
                if let p = node.attribute(forName: "properties") {
                    if !(p.stringValue ?? "").contains("cover-image") {
                        p.stringValue = (p.stringValue ?? "") + " cover-image"
                    }
                } else if let attr = XMLNode.attribute(withName: "properties", stringValue: "cover-image") as? XMLNode {
                    node.addAttribute(attr)
                }
            }
        }
        let changes = try kindleIllustrations()
        let updated = xml.xmlData(options: [.nodeCompactEmptyElement])
        let zip: Archive
        // Preserve large unrelated entries without extracting them into memory.
        if changes.isEmpty || archive.contains(where: { $0.uncompressedSize > 24_000_000 }) {
            try FileManager.default.copyItem(at: archive.url, to: target)
            zip = try Archive(url: target, accessMode: .update)
            guard let entry = zip[package] else { throw Failure(L("Cannot read this file")) }
            try zip.remove(entry)
            for (name, edit) in changes {
                guard let original = zip[name] else { throw Failure(L("Cannot read this file")) }
                try zip.remove(original)
                try zip.put(edit.name, edit.data)
            }
        } else {
            // Rebuild once. Removing entries individually rewrites the ZIP for every illustration.
            zip = try Archive(url: target, accessMode: .create)
            try zip.put("mimetype", Data("application/epub+zip".utf8))
            for entry in archive where entry.type == .file && entry.path != "mimetype" && entry.path != package {
                if let edit = changes[entry.path] {
                    try zip.put(edit.name, edit.data)
                } else {
                    try zip.put(entry.path, archive.read(entry.path))
                }
            }
        }
        try zip.put(package, updated)
        if let artwork, let replacement { try zip.put(artwork, replacement) }
    }
}

extension Vault {
    func ingest(_ input: URL) throws -> Volume {
        let ext = input.pathExtension.lowercased()
        guard Self.formats.contains(ext), try input.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
        else {
            throw Failure(L("Cannot read this file"))
        }
        let id = try Digest.file(input)
        var v = Volume(id: id, format: ext, title: input.deletingPathExtension().lastPathComponent)
        let dest = file(v)
        if !FileManager.default.fileExists(atPath: dest.path) {
            let tmp = root.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: tmp) }
            try FileManager.default.copyItem(at: input, to: tmp)
            guard try Digest.file(tmp) == id else { throw Failure(L("Cannot read this file")) }
            try FileManager.default.moveItem(at: tmp, to: dest)
        }
        if ext == "pdf", let pdf = PDFDocument(url: dest) {
            if let title = pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String, !title.isEmpty {
                v.title = title
            }
            v.author = pdf.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? ""
            v.length = pdf.pageCount
            if !FileManager.default.fileExists(atPath: jacket(id).path),
                let image = pdf.page(at: 0)?.thumbnail(of: NSSize(width: 440, height: 630), for: .cropBox)
                    .tiffRepresentation
            {
                try? saveCover(image, for: id)
            }
        } else if ext != "txt" {
            if let m = try? Engine.metadata(dest) {
                if !m.title.isEmpty { v.title = m.title }
                v.author = m.authors.joined(separator: ", ")
                v.genre = m.subjects?.first ?? ""
                v.language = m.language
                v.publisher = m.publisher ?? ""
                v.series = m.collection?.name ?? ""
                let number = m.identifier.replacingOccurrences(of: "urn:isbn:", with: "").filter(\.isNumber)
                if [10, 13].contains(number.count) { v.isbn = number }
            }
            if ext == "epub", let book = try? PackageBook(dest) {
                v.length = book.pages.count
                if !FileManager.default.fileExists(atPath: jacket(id).path), let path = book.cover,
                    let data = try? book.archive.read(path)
                {
                    try? saveCover(data, for: id)
                }
            }
        }
        return v
    }

    func saveCover(_ data: Data, for id: String) throws {
        let settings =
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 680,
            ] as CFDictionary
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(src, 0, settings),
            let bytes = NSBitmapImageRep(cgImage: image).representation(
                using: .jpeg, properties: [.compressionFactor: 0.87])
        else { throw Failure(L("Cannot read this file")) }
        try bytes.write(to: jacket(id), options: .atomic)
    }

    func plainText(_ item: Volume) throws -> String {
        if let cached = try? String(contentsOf: text(item.id), encoding: .utf8) { return cached }
        let path = file(item)
        let result: String
        switch item.format {
        case "pdf": result = PDFDocument(url: path)?.string ?? ""
        case "txt": result = try String(contentsOf: path, encoding: .utf8)
        default:
            result = String(decoding: try Engine.run(["convert", "-q", path.path, "-t", "txt"]), as: UTF8.self)
        }
        try? result.write(to: text(item.id), atomically: true, encoding: .utf8)
        return result
    }

    func kindleCopy(_ item: Volume, format: String) throws -> URL {
        let source = file(item)
        guard try Digest.file(source) == item.id else { throw Failure(L("Cannot read this file")) }
        guard item.format == "epub" else { return source }
        guard format == "azw3" || format == "kfx" else { throw Failure(L("Conversion failed")) }
        let replacement = item.customCover == true ? try Data(contentsOf: jacket(item.id)) : nil
        let imageHash = replacement.map { Digest.bytes($0) } ?? ""
        let key = Digest.bytes(
            Data(
                [item.id, item.title, item.author, item.language, item.publisher, imageHash, format, "43-v3-illustrations"].joined(
                    separator: "\u{1f}"
                ).utf8))
        let cache = root.appendingPathComponent("Conversions").appendingPathComponent(key + "." + format)
        let stamp = cache.appendingPathExtension("sha256")
        if let expected = try? String(contentsOf: stamp, encoding: .utf8), (try? Digest.file(cache)) == expected {
            return cache
        }
        let dir = root.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        let prepared = dir.appendingPathComponent("source.epub")
        let output = dir.appendingPathComponent("result." + format)
        let book = try PackageBook(source)
        try book.prepare(item, at: prepared, replacement: replacement)
        _ = try Engine.run(["convert", "-q", prepared.path, output.path])
        let data = try Data(contentsOf: output, options: .mappedIfSafe)
        guard data.count > 128,
            format == "kfx" ? data.prefix(4) == Data("CONT".utf8) : data[60..<68] == Data("BOOKMOBI".utf8)
        else { throw Failure(L("Conversion failed")) }
        if format == "kfx" {
            let info = try Engine.metadata(output)
            guard !info.title.isEmpty, (book.cover == nil && replacement == nil) || info.cover_image != nil else {
                throw Failure(L("Conversion failed"))
            }
        }
        try data.write(to: cache, options: .atomic)
        try Digest.bytes(data).write(to: stamp, atomically: true, encoding: .utf8)
        return cache
    }
}
