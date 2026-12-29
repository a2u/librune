import CoreServices
import Foundation
import ZIPFoundation

/// FSEvents coalesces changes, including changes in subfolders. A single
/// pending notification is enough because each pass compares file metadata.
private final class FolderEvents {
    private let signal: AsyncStream<Void>.Continuation
    let changes: AsyncStream<Void>
    private var stream: FSEventStreamRef?

    init(paths: [String]) {
        (changes, signal) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)
        let flags = kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagIgnoreSelf
        guard let stream = FSEventStreamCreate(
            nil, { _, info, _, _, _, _ in
                guard let info else { return }
                Unmanaged<FolderEvents>.fromOpaque(info).takeUnretainedValue().signal.yield()
            }, &context, paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.4,
            FSEventStreamCreateFlags(flags))
        else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        if FSEventStreamStart(stream) {
            self.stream = stream
        } else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }

    func requestScan() { signal.yield() }

    func stop() {
        signal.finish()
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}

private struct BookStamp: Equatable {
    let size: Int
    let modified: Date
    let created: Date?

    init?(_ file: URL) {
        // Recreate the URL to avoid returning an enumerator's cached values.
        let url = URL(fileURLWithPath: file.path)
        guard let values = try? url.resourceValues(forKeys: [
            .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey, .creationDateKey
        ]), values.isRegularFile == true, values.isSymbolicLink == false,
            let size = values.fileSize, size > 0, let modified = values.contentModificationDate
        else { return nil }
        self.size = size
        self.modified = modified
        created = values.creationDate
    }

    static func snapshot(_ roots: [URL], ignoring vault: URL) -> [URL: BookStamp] {
        var files: [URL: BookStamp] = [:]
        for file in Studio.walk(roots, excluding: vault) {
            files[file] = BookStamp(file)
        }
        return files
    }
}

extension Studio {
    func watchFolders() async {
        let paths = library.folders
        guard !demo, !paths.isEmpty else { return }
        let roots = paths.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath() }
        let storage = vault
        let events = FolderEvents(paths: roots.map(\.path))
        // Also cover files added while closed, missed events and remounted disks.
        events.requestScan()
        let recovery = Task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(90)) } catch { return }
                events.requestScan()
            }
        }
        defer {
            recovery.cancel()
            events.stop()
        }
        var previous: [URL: BookStamp] = [:]
        for await _ in events.changes {
            guard !Task.isCancelled, library.folders == paths else { return }
            let snapshot = await Task.detached(priority: .utility) {
                BookStamp.snapshot(roots, ignoring: storage.root)
            }.value
            let changed = snapshot.filter { previous[$0.key] != $0.value }
            previous = snapshot
            guard !changed.isEmpty else { continue }
            // Let Finder copies and downloads settle before parsing their contents.
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            var known = Set(library.volumes.map(\.id))
            var added = 0
            for (file, stamp) in changed {
                guard !Task.isCancelled, paths == library.folders else { return }
                let digest = await Task.detached(priority: .utility) {
                    guard BookStamp(file) == stamp else { return nil as String? }
                    if file.pathExtension.lowercased() == "epub",
                        (try? Archive(url: file, accessMode: .read, pathEncoding: nil)) == nil { return nil }
                    return try? Digest.file(file)
                }.value
                guard let digest else {
                    previous[file] = nil
                    continue
                }
                if known.contains(digest) { continue }
                while isBusy || candidate != nil {
                    do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
                }
                guard !Task.isCancelled, paths == library.folders else { return }
                guard !library.volumes.contains(where: { $0.id == digest }) else { continue }
                importing = true
                defer { importing = false }
                let book = await Task.detached(priority: .utility) {
                    guard BookStamp(file) == stamp, let book = try? storage.ingest(file),
                        book.id == digest, BookStamp(file) == stamp else { return nil as Volume? }
                    return book
                }.value
                guard !Task.isCancelled, paths == library.folders else { return }
                guard let book else {
                    previous[file] = nil
                    continue
                }
                known.insert(book.id)
                library.volumes.append(book)
                added += 1
            }
            if added > 0 { flash(L("Added") + " · \(added)") }
        }
    }
}
