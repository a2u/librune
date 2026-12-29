import CryptoKit
import Foundation
import ZIPFoundation

struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

struct Volume: Codable, Identifiable, Hashable {
    let id: String
    var format: String
    var title: String
    var author = ""
    var series = ""
    var publisher = ""
    var language = ""
    var isbn = ""
    var genre = ""
    var tags = ""
    var customCover: Bool?
    var favorite = false
    var archived = false
    var created = Date()
    var opened: Date?
    var sent: Date?
    var position = 0
    var scroll: Double?
    var length = 0
    var progress: Double {
        length > 0 ? min(1, (Double(position) + (format == "pdf" ? 1 : (scroll ?? 0))) / Double(length)) : 0
    }
    var tokens: [String] {
        tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
    var fileName: String { id + "." + format }
    var displayAuthor: String { author.isEmpty ? L("Unknown author") : author }
    var fields: String {
        [title, author, series, publisher, genre, tags, isbn, language, format].joined(separator: " ")
    }
}

struct Excerpt: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var book: String?
    var source: String
    var quote: String
    var comment = ""
    var topic = ""
    var color = 0
    var page: Int?
    var date = Date()
    // Standalone notes use UUIDs. Kindle clippings use a digest and may have
    // a real book title identical to the previous app name.
    var displaySource: String {
        guard book == nil, UUID(uuidString: id) != nil else { return source }
        return source == "Papyro" || source == "Listral" ? "Librune" : source
    }
    var markdown: String {
        "## " + displaySource + "\n\n"
            + (quote.isEmpty ? "" : "> " + quote.replacingOccurrences(of: "\n", with: "\n> ") + "\n\n") + comment
            + (topic.isEmpty ? "" : "\n\n#" + topic)
    }
}

struct Transfer: Codable, Identifiable, Hashable {
    var id: String
    var target: String?
    var issue: String?
}

struct CollectionFile: Codable {
    var volumes: [Volume] = []
    var notes: [Excerpt] = []
    var outbox: [Transfer] = []
    var folders: [String] = []
    var feeds = ["https://www.gutenberg.org/ebooks.opds/"]
    var preferred = "kfx"
    var automatic = true
    var kindleID: String?
    var kindleName: String?
    var readingSize = 21.0
    var sepia = false

    mutating func enqueue(_ id: String) {
        guard volumes.contains(where: { $0.id == id && !$0.archived }) else { return }
        outbox.removeAll { $0.id == id }
        outbox.append(Transfer(id: id, target: kindleID))
    }
    mutating func trash(_ id: String, _ value: Bool) {
        guard let index = volumes.firstIndex(where: { $0.id == id }) else { return }
        volumes[index].archived = value
        if value { outbox.removeAll { $0.id == id } }
    }
    mutating func ingestClippings(_ text: String) {
        var known = Set(notes.map(\.id))
        for chunk in text.replacingOccurrences(of: "\r", with: "").components(separatedBy: "==========") {
            let lines = chunk.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n")
            guard lines.count >= 3 else { continue }
            let title = lines[0].replacingOccurrences(of: "\u{feff}", with: "")
            let quote = lines.dropFirst(2).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            let id = Digest.bytes(Data(lines.joined(separator: "\n").utf8))
            guard !quote.isEmpty, known.insert(id).inserted else { continue }
            let matches = volumes.filter { title == $0.title || title.hasPrefix($0.title + " (") }
            notes.insert(
                Excerpt(id: id, book: matches.count == 1 ? matches.first?.id : nil, source: title, quote: quote), at: 0)
        }
    }
}

enum Digest {
    static func bytes(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    static func file(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var state = SHA256()
        while let block = try handle.read(upToCount: 1024 * 1024), !block.isEmpty { state.update(data: block) }
        return state.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

struct Vault {
    static let formats: Set<String> = ["epub", "pdf", "azw", "azw3", "mobi", "kfx", "txt"]
    let root: URL
    var db: URL { root.appendingPathComponent("collection.json") }
    func asset(_ name: String) -> URL { root.appendingPathComponent("Media").appendingPathComponent(name) }
    func file(_ v: Volume) -> URL { asset(v.fileName) }
    func jacket(_ id: String) -> URL { asset(id + ".jpg") }
    func text(_ id: String) -> URL { root.appendingPathComponent("Search/" + id + ".txt") }
    func setup() throws {
        for name in ["Media", "Recovery", "Search", "Conversions"] {
            try FileManager.default.createDirectory(
                at: root.appendingPathComponent(name), withIntermediateDirectories: true)
        }
    }
    func decode(_ data: Data) throws -> CollectionFile {
        let list = try JSONDecoder().decode(CollectionFile.self, from: data)
        let ids = Set(list.volumes.map(\.id))
        guard ids.count == list.volumes.count,
            list.volumes.allSatisfy({
                $0.id.count == 64 && $0.id.allSatisfy(\.isHexDigit) && Self.formats.contains($0.format)
            }), ["kfx", "azw3"].contains(list.preferred),
            list.outbox.allSatisfy({ ids.contains($0.id) })
        else { throw Failure(L("Invalid backup")) }
        return list
    }
    func load() throws -> CollectionFile {
        try setup()
        guard FileManager.default.fileExists(atPath: db.path) else { return CollectionFile() }
        let data = try Data(contentsOf: db)
        let list = try decode(data)
        let day = String(Date.now.ISO8601Format().prefix(10))
        let recovery = root.appendingPathComponent("Recovery")
        let path = recovery.appendingPathComponent(day + ".json")
        if !FileManager.default.fileExists(atPath: path.path) {
            try data.write(to: path, options: .atomic)
            for item in try FileManager.default.contentsOfDirectory(at: recovery, includingPropertiesForKeys: nil)
                .filter({ $0.pathExtension == "json" }).sorted(by: { $0.lastPathComponent > $1.lastPathComponent })
                .dropFirst(30)
            {
                try? FileManager.default.removeItem(at: item)
            }
        }
        return list
    }
    func save(_ list: CollectionFile) throws { try JSONEncoder().encode(list).write(to: db, options: .atomic) }
    func backup(_ list: CollectionFile, to destination: URL) throws {
        let temp = root.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temp) }
        let archive = try Archive(url: temp, accessMode: .create)
        try archive.put("collection.json", JSONEncoder().encode(list))
        for item in list.volumes {
            try archive.addEntry(with: item.fileName, fileURL: file(item))
            let cover = jacket(item.id)
            if FileManager.default.fileExists(atPath: cover.path) {
                try archive.addEntry(with: cover.lastPathComponent, fileURL: cover)
            }
        }
        try Data(contentsOf: temp, options: .mappedIfSafe).write(to: destination, options: .atomic)
    }
    func restore(from source: URL, into existing: CollectionFile) throws -> CollectionFile {
        let archive = try Archive(url: source, accessMode: .read)
        let imported = try decode(archive.read("collection.json", max: 32_000_000))
        var list = existing
        var ids = Set(existing.volumes.map(\.id))
        for item in imported.volumes where ids.insert(item.id).inserted {
            let data = try archive.read(item.fileName, max: 512_000_000)
            guard Digest.bytes(data) == item.id else { throw Failure(L("Invalid backup")) }
            try data.write(to: file(item), options: .atomic)
            if let cover = try? archive.read(jacket(item.id).lastPathComponent) {
                try cover.write(to: jacket(item.id), options: .atomic)
            }
            list.volumes.append(item)
        }
        var notes = Set(existing.notes.map(\.id))
        list.notes += imported.notes.filter { notes.insert($0.id).inserted }
        // Never start external requests, watch folders or queue sends from an imported archive.
        return list
    }
}

extension Archive {
    func put(_ path: String, _ data: Data) throws {
        try addEntry(with: path, type: .file, uncompressedSize: Int64(data.count)) { offset, size in
            data.subdata(in: Int(offset)..<Swift.min(data.count, Int(offset) + size))
        }
    }
    func read(_ path: String, max: Int = 24_000_000) throws -> Data {
        guard let entry = self[path], entry.type == .file, entry.uncompressedSize <= max else {
            throw Failure(L("Cannot read this file"))
        }
        var out = Data()
        let crc = try extract(entry) { part in
            guard out.count + part.count <= max else { throw Failure(L("Cannot read this file")) }
            out.append(part)
        }
        guard crc == entry.checksum else { throw Failure(L("Cannot read this file")) }
        return out
    }
}
