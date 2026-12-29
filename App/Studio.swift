import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

enum Desk: String, CaseIterable {
    case library = "Library"
    case notes = "Notebook"
    case kindle = "Kindle"
    case catalogs = "Catalogs"
    var glyph: String {
        switch self {
        case .library: "books.vertical"
        case .notes: "pencil.and.list.clipboard"
        case .kindle: "ipad.gen1"
        case .catalogs: "globe"
        }
    }
}

enum Shelf: String, CaseIterable {
    case all = "All books"
    case reading = "Reading"
    case favorites = "Favorites"
    case recent = "Recent"
    case delivered = "Sent"
    case waiting = "Queued"
    case archived = "Trash"

    func includes(_ book: Volume, pending: Set<String>, since cutoff: Date) -> Bool {
        if book.archived { return self == .archived }
        switch self {
        case .all: return true
        case .reading: return book.opened != nil
        case .recent: return book.created > cutoff
        case .favorites: return book.favorite
        case .delivered: return book.sent != nil
        case .waiting: return pending.contains(book.id)
        case .archived: return false
        }
    }
}

enum Category: String, CaseIterable {
    case author = "Authors"
    case series = "Book series"
    case genre = "Genres"
    case tag = "Tags"
    case format = "Formats"

    func values(in book: Volume) -> [String] {
        switch self {
        case .author: return [book.author]
        case .series: return [book.series]
        case .genre: return [book.genre]
        case .tag: return Array(Set(book.tokens))
        case .format: return [book.format]
        }
    }
}

struct LibraryResults {
    var books: [Volume] = []
    var counts: [Shelf: Int] = [:]
    var categories: [Category: [String: Int]] = [:]
}

enum Ordering: String, CaseIterable {
    case added = "Date added"
    case author = "Author"
    case title = "Title"
    case series = "Series"
}

@MainActor
final class Studio: ObservableObject {
    let vault: Vault
    let browser = CatalogBrowser()
    private let probe: @Sendable () throws -> Kindle?
    @Published var library: CollectionFile {
        didSet {
            do {
                try vault.save(library)
                saveFailed = false
            } catch {
                saveFailed = true
                issue = error.localizedDescription
            }
        }
    }
    @Published var desk = Desk.library
    @Published var shelf = Shelf.all
    @Published var expandedCategories = Set<Category>()
    @Published var order = Ordering.added
    @Published var tag = ""
    @Published var format = ""
    @Published var writer = ""
    @Published var series = ""
    @Published var genre = ""
    @Published var search = ""
    @Published var fulltext = false
    @Published var hits = Set<String>()
    @Published var detail: BookDraft?
    @Published var pendingDetail: DetailAction?
    private(set) var saveFailed = false
    @Published var reader: Volume?
    @Published var issue: String?
    @Published var activity: String?
    @Published var message: String?
    @Published var device: Kindle?
    @Published var kindleFiles: [String] = [] {
        didSet {
            lastScan = .now
            inventory = KindleEntry.inventory(kindleFiles, library: library.volumes)
            scannedFormats = [:]
            for entry in inventory {
                if let id = entry.volumeID { scannedFormats[id, default: []].insert(entry.format) }
            }
        }
    }
    private(set) var lastScan = Date.distantPast
    private(set) var inventory: [KindleEntry] = []
    private var scannedFormats: [String: Set<String>] = [:]
    func kindleFormats(_ id: String) -> [String] {
        device == nil ? [] : scannedFormats[id]?.sorted() ?? []
    }
    @Published private(set) var sendingID: String?
    private var pendingScan = false
    func onKindle(_ id: String) -> Bool { device != nil && scannedFormats[id] != nil }
    @Published var previewWelcome = false
    @Published var candidate: Kindle?
    private var pairingAction = DeviceAction.refresh
    private var attachments = Set<UInt64>()
    private var discoveryTask: Task<Void, Never>?
    private var attachmentRevision = 0

    enum DeviceAction {
        case refresh, send, importNotes, automatic, discover, browse
    }

    private var readyQueue: Bool {
        library.outbox.contains { $0.issue == nil && ($0.target == nil || $0.target == library.kindleID) }
    }
    var pairingWillSend: Bool { pairingAction != .browse && pairingAction != .importNotes && readyQueue }

    // Give MTP or the mounted volume time to become readable. A known
    // Kindle reconnects on attachment even when there is nothing to send.
    func usbChanged(
        _ ids: Set<UInt64>, delays: [Duration] = [.milliseconds(800), .seconds(2), .seconds(5), .seconds(12)]
    ) {
        guard !demo, ids != attachments else { return }
        attachments = ids
        attachmentRevision += 1
        discoveryTask?.cancel()
        candidate = nil
        if device != nil {
            device = nil
            kindleFiles = []
        }
        guard ids.count == 1 else { return }
        discoveryTask = Task { [weak self] in
            for delay in delays {
                do {
                    try await Task.sleep(for: delay)
                    while let self, self.isBusy || self.issue != nil || self.pendingDetail != nil {
                        try await Task.sleep(for: .milliseconds(300))
                    }
                } catch { return }
                guard let self, !Task.isCancelled, self.device == nil, self.candidate == nil else { return }
                self.connect(.discover)
            }
        }
    }

    @Published var importing = false
    @Published var handlingDevice = false
    @Published var searchBusy = false
    @Published var imageEpoch = 0
    @Published var savingBackup = false
    var searchTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    var demo: Bool
    var isBusy: Bool { importing || handlingDevice || savingBackup }

    init(root: URL, demo: Bool = false, probe: @escaping @Sendable () throws -> Kindle? = { try Kindle.scan() }) throws
    {
        self.probe = probe
        self.vault = Vault(root: root)
        self.demo = demo
        self.library = try vault.load()
    }
    func flash(_ text: String) {
        message = text
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { message = nil }
        }
    }
    var selected: [Volume] { libraryResults.books }
    var libraryResults: LibraryResults {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let pending = Set(library.outbox.map(\.id))
        let since = Date(timeIntervalSinceNow: -30 * 86400)
        let choices: [Category: String] = [.tag: tag, .format: format, .author: writer, .series: series, .genre: genre]
        var result = LibraryResults()
        for book in library.volumes {
            guard q.isEmpty || book.fields.localizedStandardContains(q) || (fulltext && hits.contains(book.id)) else {
                continue
            }
            let current = shelf.includes(book, pending: pending, since: since)
            // While filtering, keep alternatives available within the same group.
            let misses = choices.compactMap { key, value in
                !value.isEmpty && !key.values(in: book).contains(value) ? key : nil
            }
            if current && misses.count <= 1 {
                for key in Category.allCases where misses.isEmpty || misses.first == key {
                    for value in key.values(in: book) where !value.isEmpty {
                        result.categories[key, default: [:]][value, default: 0] += 1
                    }
                }
            }
            guard misses.isEmpty else { continue }
            for group in Shelf.allCases where group.includes(book, pending: pending, since: since) {
                result.counts[group, default: 0] += 1
            }
            if current { result.books.append(book) }
        }
        result.books.sort { a, b in
            if shelf == .reading { return a.opened ?? .distantPast > b.opened ?? .distantPast }
            switch order {
            case .added: return a.created > b.created
            case .author: return a.author.localizedStandardCompare(b.author) == .orderedAscending
            case .title: return a.title.localizedStandardCompare(b.title) == .orderedAscending
            case .series: return (a.series + a.title).localizedStandardCompare(b.series + b.title) == .orderedAscending
            }
        }
        return result
    }
    func searchInside() {
        searchTask?.cancel()
        hits = []
        searchBusy = false
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard fulltext, !query.isEmpty else { return }
        let v = vault
        let books = library.volumes
        searchBusy = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            for item in books {
                if Task.isCancelled { return }
                let match = await Task.detached(priority: .utility) {
                    (try? v.plainText(item).localizedStandardContains(query)) == true
                }.value
                if Task.isCancelled { return }
                if match { hits.insert(item.id) }
            }
            searchBusy = false
        }
    }
    func mutate(_ id: String, _ action: (inout Volume) -> Void) {
        if let n = library.volumes.firstIndex(where: { $0.id == id }) { action(&library.volumes[n]) }
    }
    func open(_ item: Volume) {
        mutate(item.id) { $0.opened = .now }
        reader = library.volumes.first { $0.id == item.id }
    }
    func setNote(_ entry: Excerpt) {
        if let n = library.notes.firstIndex(where: { $0.id == entry.id }) {
            library.notes[n] = entry
        } else {
            library.notes.insert(entry, at: 0)
        }
    }
    var filters: [String] { [tag, format.uppercased(), writer, series, genre].filter { !$0.isEmpty } }
    func resetFilters() {
        tag = ""
        format = ""
        writer = ""
        series = ""
        genre = ""
    }
    func pick(folder: Bool = false) {
        guard !isBusy else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = folder
        panel.canChooseFiles = !folder
        if !folder { panel.allowedContentTypes = Vault.formats.compactMap { UTType(filenameExtension: $0) } }
        if panel.runModal() == .OK {
            if folder { library.folders = Array(Set(library.folders + panel.urls.map(\.path))).sorted() }
            load(panel.urls)
        }
    }
    static nonisolated func walk(_ urls: [URL], excluding vault: URL? = nil) -> [URL] {
        let vault = vault?.resolvingSymlinksInPath()
        var result: [URL] = []
        for url in urls {
            if let vault {
                let path = url.resolvingSymlinksInPath().path
                if path == vault.path || path.hasPrefix(vault.path + "/") { continue }
            }
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                guard
                    let files = FileManager.default.enumerator(
                        at: url, includingPropertiesForKeys: [.isSymbolicLinkKey],
                        options: [.skipsHiddenFiles, .skipsPackageDescendants])
                else { continue }
                for case let file as URL in files {
                    if let vault, file.lastPathComponent == vault.lastPathComponent,
                        file.resolvingSymlinksInPath().path == vault.path
                    {
                        files.skipDescendants()
                        continue
                    }
                    guard Vault.formats.contains(file.pathExtension.lowercased()) else { continue }
                    if (try? file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false {
                        result.append(file)
                    }
                }
            } else if Vault.formats.contains(url.pathExtension.lowercased()) {
                result.append(url)
            }
        }
        return result
    }
    func load(_ urls: [URL]) {
        guard !isBusy else { return }
        importing = true
        let v = vault
        Task {
            defer {
                importing = false
                activity = nil
            }
            let paths = await Task.detached { Self.walk(urls, excluding: v.root) }.value
            guard !paths.isEmpty else {
                if !urls.allSatisfy({ library.folders.contains($0.path) }) { issue = L("No supported books") }
                return
            }
            var known = Set(library.volumes.map(\.id))
            var added = 0
            var errors = [String]()
            for (i, path) in paths.enumerated() {
                activity = L("Importing") + " \(i+1)/\(paths.count)"
                do {
                    let book = try await Task.detached(priority: .userInitiated) { try v.ingest(path) }.value
                    if known.insert(book.id).inserted {
                        library.volumes.append(book)
                        added += 1
                    }
                } catch { errors.append(path.lastPathComponent + " — " + error.localizedDescription) }
            }
            shelf = .all
            resetFilters()
            search = ""
            desk = .library
            if !errors.isEmpty { issue = errors.prefix(5).joined(separator: "\n") }
            flash(L("Added") + " · \(added)   " + L("Duplicates") + " · \(paths.count - added - errors.count)")
        }
    }
    func backup(restore: Bool) {
        guard !isBusy else { return }
        let panel: NSSavePanel = restore ? NSOpenPanel() : NSSavePanel()
        panel.allowedContentTypes = [.zip]
        if !restore { panel.nameFieldStringValue = "Librune-" + Date.now.ISO8601Format().prefix(10) + ".zip" }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let v = vault
        let current = library
        savingBackup = true
        activity = restore ? L("Restore") : L("Backup")
        Task {
            defer {
                savingBackup = false
                activity = nil
            }
            do {
                if restore {
                    let restored = try await Task.detached { try v.restore(from: url, into: current) }.value
                    let ids = Set(library.volumes.map(\.id))
                    let notes = Set(library.notes.map(\.id))
                    library.volumes += restored.volumes.filter { !ids.contains($0.id) }
                    library.notes += restored.notes.filter { !notes.contains($0.id) }
                } else {
                    try await Task.detached { try v.backup(current, to: url) }.value
                }
                flash(L("Done"))
            } catch { issue = error.localizedDescription }
        }
    }
    func download(_ item: Listing) {
        guard let suffix = item.format, !isBusy else { return }
        let v = vault
        importing = true
        activity = L("Downloading")
        Task {
            defer {
                importing = false
                activity = nil
            }
            do {
                let data = try await Discovery.data(item.destination, limit: 160_000_000)
                guard suffix == "pdf" ? data.starts(with: Data("%PDF".utf8)) : data.starts(with: [80, 75, 3, 4]) else {
                    throw Failure(L("Download failed"))
                }
                let input = v.root.appendingPathComponent(UUID().uuidString + "." + suffix)
                defer { try? FileManager.default.removeItem(at: input) }
                try data.write(to: input, options: .atomic)
                let book = try await Task.detached { try v.ingest(input) }.value
                if library.volumes.contains(where: { $0.id == book.id }) {
                    flash(L("Already in library"))
                } else {
                    library.volumes.append(book)
                    flash(L("Added") + " · " + book.title)
                }
            } catch { issue = error.localizedDescription }
        }
    }
    func send(_ books: [Volume]) {
        let eligible = books.filter { !$0.archived && $0.id != sendingID }
        guard !eligible.isEmpty, !importing, !savingBackup else { return }
        var updated = library
        for book in eligible { updated.enqueue(book.id) }
        library = updated
        flash(L("Queued") + " · " + (eligible.count == 1 ? eligible[0].title : String(eligible.count)))
        if handlingDevice { pendingScan = true } else { connect(.send) }
    }
    func pair(_ kindle: Kindle) {
        candidate = nil
        // Confirm the same serial again before saving a pairing or sending.
        connect(pairingAction, confirmed: kindle.id)
    }
    func connect(_ action: DeviceAction, confirmed: String? = nil) {
        guard !demo, !isBusy, candidate == nil else { return }
        // Periodic checks are only for pending transfers. USB discovery is independent.
        if action == .automatic && (!library.automatic || library.kindleID == nil || !readyQueue) { return }
        let manual = action != .automatic && action != .discover
        let revision = attachmentRevision
        handlingDevice = true
        let probe = self.probe
        let v = vault
        Task {
            defer {
                handlingDevice = false
                activity = nil
                if pendingScan {
                    pendingScan = false
                    if library.outbox.contains(where: { $0.issue == nil }) { connect(.send) }
                }
            }
            do {
                if manual { activity = L("Looking for Kindle") }
                let result = try await Task.detached(operation: { try probe() }).value
                guard revision == attachmentRevision else { return }
                guard let found = result else {
                    device = nil
                    kindleFiles = []
                    if manual && action != .send { issue = L("Connect and unlock your Kindle") }
                    if action == .send { flash(L("Queued") + " · " + L("Connect and unlock your Kindle")) }
                    return
                }
                if let target = library.kindleID, target != found.id {
                    discoveryTask?.cancel()
                    throw Failure(L("Another Kindle is paired"))
                }
                if let confirmed {
                    guard found.id == confirmed else { throw Failure(L("Check the Kindle connection")) }
                    if library.kindleID == nil { library.kindleID = found.id }
                } else if library.kindleID == nil {
                    discoveryTask?.cancel()
                    pairingAction = action == .discover ? (library.automatic && readyQueue ? .send : .browse) : action
                    candidate = found
                    return
                }
                if manual { discoveryTask?.cancel() }
                let alreadyConnected = device?.id == found.id
                device = found
                if library.kindleName != found.name { library.kindleName = found.name }
                if action == .importNotes {
                    if !alreadyConnected {
                        let files = try await Task.detached { try found.list() }.value
                        guard revision == attachmentRevision else { return }
                        kindleFiles = files
                    }
                    activity = L("Import Kindle notes")
                    do {
                        let text = try await Task.detached { try found.clippings() }.value
                        guard revision == attachmentRevision else { return }
                        var updated = library
                        updated.ingestClippings(text)
                        let added = updated.notes.count - library.notes.count
                        if added > 0 { library = updated }
                        flash(added > 0 ? L("Added") + " · \(added)" : L("No new Kindle notes"))
                    } catch Kindle.ClippingsError.missing {
                        guard revision == attachmentRevision else { return }
                        flash(L("My Clippings.txt was not found on this Kindle."))
                    } catch {
                        // A file read error alone does not mean the USB connection was lost.
                        guard revision == attachmentRevision else { return }
                        let current = try await Task.detached { try probe() }.value
                        guard revision == attachmentRevision else { return }
                        guard current?.id == found.id else { throw Failure(L("Check the Kindle connection")) }
                        issue = L("Could not read My Clippings.txt.")
                    }
                    return
                }
                let snapshot = try await Task.detached { try found.list() }.value
                guard revision == attachmentRevision else { return }
                discoveryTask?.cancel()
                kindleFiles = snapshot
                guard action != .browse, manual || library.automatic else { return }
                let tasks = library.outbox.filter { $0.issue == nil && ($0.target == nil || $0.target == found.id) }
                for transfer in tasks {
                    guard revision == attachmentRevision, library.outbox.contains(transfer),
                        let book = library.volumes.first(where: { $0.id == transfer.id && !$0.archived })
                    else { continue }
                    sendingID = book.id
                    defer { sendingID = nil }
                    let fmt = library.preferred
                    do {
                        activity =
                            (book.format == "epub" ? L("Converting") + " · " + fmt.uppercased() : L("Preparing"))
                            + " — " + book.title
                        let output = try await Task.detached { try v.kindleCopy(book, format: fmt) }.value
                        guard revision == attachmentRevision, library.outbox.contains(transfer) else { continue }
                        activity = L("Sending") + " · " + book.title
                        try await Task.detached { try found.send(output, book: book) }.value
                        mutate(book.id) { $0.sent = .now }
                        library.outbox.removeAll { $0.id == transfer.id }
                        flash(L("Sent to Kindle") + " · " + output.pathExtension.uppercased() + " · " + book.title)
                    } catch {
                        if let i = library.outbox.firstIndex(where: { $0.id == transfer.id }) {
                            library.outbox[i].issue = error.localizedDescription
                        }
                        issue = book.title + "\n" + error.localizedDescription
                        break
                    }
                }
                if !tasks.isEmpty && revision == attachmentRevision {
                    let updated = try await Task.detached { try found.list() }.value
                    if revision == attachmentRevision { kindleFiles = updated }
                }
            } catch {
                guard revision == attachmentRevision else { return }
                device = nil
                kindleFiles = []
                if manual { issue = error.localizedDescription }
            }
        }
    }
}
