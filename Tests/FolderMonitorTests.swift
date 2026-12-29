import XCTest

@testable import Librune

@MainActor
final class FolderMonitorTests: XCTestCase {
    private func waitFor(_ count: Int, in studio: Studio) async throws {
        for _ in 0..<120 where studio.library.volumes.count < count {
            try await Task.sleep(for: .milliseconds(75))
        }
        XCTAssertEqual(studio.library.volumes.count, count)
    }

    private func copyFromAnotherProcess(_ source: URL, to destination: URL) throws {
        let copy = Process()
        copy.executableURL = URL(fileURLWithPath: "/bin/cp")
        copy.arguments = [source.path, destination.path]
        try copy.run()
        copy.waitUntilExit()
        XCTAssertEqual(copy.terminationStatus, 0)
    }

    func testStartupAndLiveNestedImportWithoutDuplicatesOrFocusChange() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let library = root.appendingPathComponent("Library")
        let folder = root.appendingPathComponent("Inbox")
        let nested = folder.appendingPathComponent("Books")
        try fm.createDirectory(at: nested, withIntermediateDirectories: true)
        let saved = try Studio(root: library)
        saved.library.folders = [folder.path]
        let first = folder.appendingPathComponent("A.txt")
        try Data("First book".utf8).write(to: first)
        try Data("Partial".utf8).write(to: nested.appendingPathComponent("loading.epub"))
        try Data("Private".utf8).write(to: nested.appendingPathComponent(".hidden.txt"))
        let studio = try Studio(root: library)
        studio.search = "current filter"
        studio.desk = .notes
        let watcher = Task { await studio.watchFolders() }
        defer { watcher.cancel() }
        try await waitFor(1, in: studio)
        let book = try XCTUnwrap(studio.library.volumes.first)
        studio.library.trash(book.id, true)
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/Examples/10.epub")
        studio.savingBackup = true
        try copyFromAnotherProcess(first, to: nested.appendingPathComponent("Same.txt"))
        try copyFromAnotherProcess(fixture, to: nested.appendingPathComponent("New.EPUB"))
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(studio.library.volumes.count, 1)
        studio.savingBackup = false
        try await waitFor(2, in: studio)
        XCTAssertEqual(studio.library.volumes.last?.id, try Digest.file(fixture))
        XCTAssertTrue(studio.library.volumes[0].archived)
        XCTAssertEqual(studio.search, "current filter")
        XCTAssertTrue(studio.desk == .notes)
        XCTAssertNil(studio.issue)
        XCTAssertTrue(studio.library.outbox.isEmpty)
        watcher.cancel()
        await watcher.value
        XCTAssertEqual(try studio.vault.load().volumes.count, 2)
    }

    func testRemovingFolderCancelsAnUnfinishedImportAndIgnoresManagedFiles() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
        defer { try? fm.removeItem(at: root) }
        let studio = try Studio(root: root.appendingPathComponent("Library"))
        studio.library.folders = [root.path]
        try Data("Internal".utf8).write(to: studio.vault.asset("ignore.txt"))
        let input = root.appendingPathComponent("new.txt")
        try Data("Sample".utf8).write(to: input)
        XCTAssertEqual(Studio.walk([root], excluding: studio.vault.root).map(\.lastPathComponent), ["new.txt"])
        let watcher = Task { await studio.watchFolders() }
        try await Task.sleep(for: .milliseconds(200))
        studio.library.folders = []
        watcher.cancel()
        await watcher.value
        XCTAssertTrue(studio.library.volumes.isEmpty)
    }
}
