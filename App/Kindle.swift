import AppKit

struct Kindle: Identifiable {
    let name: String
    let disk: URL?
    let serial: String
    var id: String { Digest.bytes(Data(serial.utf8)) }
    var mode: String { disk == nil ? "MTP" : "USB" }

    static func scan() throws -> Kindle? {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeUUIDStringKey, .volumeIsRemovableKey]
        for mount in FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: Array(keys), options: [.skipHiddenVolumes]) ?? []
        {
            guard mount.path.hasPrefix("/Volumes/"), let v = try? mount.resourceValues(forKeys: keys),
                v.volumeIsRemovable == true, let name = v.volumeName, name.lowercased().hasPrefix("kindle"),
                let serial = v.volumeUUIDString, let docs = try? directory(mount)
            else { continue }
            return Kindle(name: name, disk: docs, serial: serial)
        }
        return try parseScan(bridge(["scan"]))
    }
    static func parseScan(_ result: String) throws -> Kindle? {
        guard !result.isEmpty else { return nil }
        for row in result.components(separatedBy: "\n") where row.hasPrefix("LIBRUNE\t") {
            let parts = row.components(separatedBy: "\t")
            guard parts.count == 3, !parts[1].isEmpty, !parts[2].isEmpty else { break }
            return Kindle(name: parts[2], disk: nil, serial: parts[1])
        }
        throw Failure(L("Could not identify this Kindle. Reconnect it by USB and try again."))
    }
    static func directory(_ mount: URL) throws -> URL {
        let docs = mount.appendingPathComponent("documents")
        let res = try docs.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard res.isDirectory == true, res.isSymbolicLink != true else { throw Failure(L("Connect Kindle")) }
        return docs
    }
    static func bridge(_ args: [String]) throws -> String {
        guard let executable = Bundle.main.url(forAuxiliaryExecutable: "KindleLink") else {
            throw Failure(L("MTP unavailable"))
        }
        let job = Process()
        job.executableURL = executable
        job.arguments = args
        let stream = Pipe()
        job.standardOutput = stream
        job.standardError = FileHandle.nullDevice
        try job.run()
        let timeout = DispatchWorkItem { if job.isRunning { job.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 180, execute: timeout)
        defer { timeout.cancel() }
        let bytes = stream.fileHandleForReading.readDataToEndOfFile()
        job.waitUntilExit()
        guard job.terminationReason == .exit else { throw Failure(L("MTP unavailable")) }
        return try bridgeResult(status: job.terminationStatus, output: bytes, scanning: args.first == "scan")
    }
    enum ClippingsError: Error { case missing }

    static func bridgeResult(status: Int32, output bytes: Data, scanning: Bool) throws -> String {
        switch status {
        case 0: return String(decoding: bytes, as: UTF8.self)
        case 2 where scanning: return ""
        case 3: throw Failure(L("Cannot read the documents folder. Unlock your Kindle and try again."))
        case 8: throw Failure(L("Cannot open the USB connection. Close other apps using your Kindle and try again."))
        case 9: throw Failure(L("Could not identify this Kindle. Reconnect it by USB and try again."))
        case 4: throw ClippingsError.missing
        case 10: throw Failure(L("Could not read My Clippings.txt."))
        case 6: throw Failure(L("File already exists"))
        default: throw Failure(L("Check the Kindle connection"))
        }
    }
    static func bookPaths(_ paths: [String]) -> [String] {
        let formats = Vault.formats.union(["azw4", "azw8", "prc"])
        return Set(paths.filter { path in
            let parts = path.split(separator: "/", omittingEmptySubsequences: false)
            guard let file = parts.last, file.lowercased() != "my clippings.txt",
                !parts.contains(where: { $0.isEmpty || $0.hasPrefix(".") }),
                !parts.dropLast().contains(where: { $0.lowercased().hasSuffix(".sdr") })
            else { return false }
            return formats.contains((path as NSString).pathExtension.lowercased())
        }).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func listedPaths(_ output: String) -> [String] {
        bookPaths(output.components(separatedBy: "\n").compactMap {
            $0.hasPrefix("BOOK\t") ? String($0.dropFirst(5)) : nil
        })
    }

    func list() throws -> [String] {
        guard let disk else { return Self.listedPaths(try Self.bridge(["list", serial])) }
        let root = try Self.directory(disk.deletingLastPathComponent())
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .isDirectoryKey]
        var files: [String] = []
        func visit(_ folder: URL, prefix: String, depth: Int) throws {
            guard depth < 64 else {
                throw Failure(L("Cannot read the documents folder. Unlock your Kindle and try again."))
            }
            for url in try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])
            {
                let info = try url.resourceValues(forKeys: keys)
                guard info.isSymbolicLink != true else { continue }
                let path = prefix + url.lastPathComponent
                if info.isDirectory == true {
                    if url.pathExtension.lowercased() != "sdr" {
                        try visit(url, prefix: path + "/", depth: depth + 1)
                    }
                } else if info.isRegularFile == true { files.append(path) }
            }
        }
        try visit(root, prefix: "", depth: 0)
        return Self.bookPaths(files)
    }
    func send(_ file: URL, book: Volume) throws {
        let safe = book.title.components(
            separatedBy: CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters)
        ).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        let leaf = String(safe.prefix(54)) + "-" + book.id.prefix(8) + "." + file.pathExtension
        if let disk {
            let folder = try Self.directory(disk.deletingLastPathComponent())
            if folder.path.hasPrefix("/Volumes/") {
                guard
                    try folder.deletingLastPathComponent().resourceValues(forKeys: [.volumeUUIDStringKey])
                        .volumeUUIDString == serial
                else {
                    throw Failure(L("Check the Kindle connection"))
                }
            }
            let destination = folder.appendingPathComponent(leaf)
            if FileManager.default.fileExists(atPath: destination.path) {
                guard try Digest.file(destination) == Digest.file(file) else { throw Failure(L("File already exists")) }
                return
            }
            let temp = folder.appendingPathComponent("." + UUID().uuidString + ".part")
            defer { try? FileManager.default.removeItem(at: temp) }
            try FileManager.default.copyItem(at: file, to: temp)
            guard try Digest.file(temp) == Digest.file(file) else { throw Failure(L("Transfer failed")) }
            try FileManager.default.moveItem(at: temp, to: destination)
        } else {
            _ = try Self.bridge(["send", serial, file.path, leaf])
        }
    }
    func clippings() throws -> String {
        if let disk {
            do {
                return try String(contentsOf: disk.appendingPathComponent("My Clippings.txt"), encoding: .utf8)
            } catch CocoaError.fileReadNoSuchFile {
                // A missing volume is a connection error, not an empty notebook.
                _ = try Self.directory(disk.deletingLastPathComponent())
                throw ClippingsError.missing
            }
        }
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        _ = try Self.bridge(["notes", serial, path.path])
        return try String(contentsOf: path, encoding: .utf8)
    }
}


struct KindleEntry: Identifiable {
    let path: String
    let format: String
    let title: String
    let author: String
    let volumeID: String?
    var id: String { path }

    static func inventory(_ files: [String], library: [Volume]) -> [Self] {
        // Only match unambiguous Librune IDs. Never infer identity from a similar title.
        let groups = Dictionary(grouping: library) { String($0.id.prefix(8)) }
        return files.map { path in
            let leaf = (path as NSString).lastPathComponent as NSString
            let stem = leaf.deletingPathExtension
            var book: Volume?
            if let separator = stem.lastIndex(of: "-") {
                let suffix = stem[stem.index(after: separator)...]
                if suffix.count == 8, suffix.allSatisfy(\.isHexDigit),
                    let group = groups[suffix.lowercased()], group.count == 1 { book = group.first }
            }
            return Self(path: path, format: leaf.pathExtension.uppercased(), title: book?.title ?? stem,
                        author: book?.author ?? "", volumeID: book?.id)
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    func matches(_ text: String) -> Bool {
        text.isEmpty || [title, author, format, path].contains { $0.localizedStandardContains(text) }
    }
}
