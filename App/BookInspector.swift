import SwiftUI
import UniformTypeIdentifiers

@MainActor final class BookDraft: ObservableObject {
    private(set) var original: Volume
    @Published var book: Volume
    @Published var replacement: Data?
    var id: String { original.id }
    var changed: Bool { book != original || replacement != nil }
    init(_ book: Volume) {
        self.original = book
        self.book = book
    }
    func reset(to saved: Volume) {
        original = saved
        book = saved
        replacement = nil
    }
    func merge(into current: inout Volume) {
        // Sending and reading can update this volume while the inspector is open.
        for key in [\Volume.title, \.author, \.series, \.genre, \.publisher, \.language, \.isbn, \.tags] {
            if book[keyPath: key] != original[keyPath: key] { current[keyPath: key] = book[keyPath: key] }
        }
        if replacement != nil { current.customCover = true }
    }
}

enum DetailAction {
    case select(String?)
    case trash
}

extension Studio {
    func inspect(_ item: Volume?) {
        guard item?.id != detail?.id else { return }
        requestDetail(.select(item?.id))
    }

    func requestDetail(_ action: DetailAction) {
        if detail?.changed == true { pendingDetail = action } else { resolveDetail(action, save: false) }
    }

    func resolveDetail(_ action: DetailAction, save: Bool) {
        pendingDetail = nil
        if save && !saveDetail() { return }
        switch action {
        case .select(let id):
            detail = library.volumes.first(where: { $0.id == id }).map(BookDraft.init)
        case .trash:
            guard !handlingDevice, let current = library.volumes.first(where: { $0.id == detail?.id }) else { return }
            library.trash(current.id, !current.archived)
            detail = nil
        }
    }

    @discardableResult func saveDetail() -> Bool {
        guard let draft = detail, draft.changed else { return true }
        guard let index = library.volumes.firstIndex(where: { $0.id == draft.id }) else {
            issue = L("Cannot read this file")
            return false
        }
        if let replacement = draft.replacement {
            do {
                try vault.saveCover(replacement, for: draft.id)
                imageEpoch += 1
            } catch {
                issue = error.localizedDescription
                return false
            }
        }
        var current = library.volumes[index]
        draft.merge(into: &current)
        library.volumes[index] = current
        guard !saveFailed else { return false }
        draft.reset(to: current)
        return true
    }
}

struct BookInspector: View {
    @EnvironmentObject private var appearance: AppearanceModel
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject private var studio: Studio
    @ObservedObject var draft: BookDraft
    @State private var hint: String?
    @State private var looking = false
    @State private var suggestion: Volume?
    @State private var lookup: Task<Void, Never>?
    private var current: Volume {
        studio.library.volumes.first { $0.id == draft.id } ?? draft.original
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(L("Book details")).font(.system(size: 21, weight: .semibold, design: look.typeface))
                Spacer()
                Button {
                    studio.mutate(draft.id) { $0.favorite.toggle() }
                } label: {
                    Image(systemName: current.favorite ? "heart.fill" : "heart")
                        .foregroundStyle(current.favorite ? Color.pink : .secondary)
                }.help(L("Favorites")).accessibilityLabel(L("Favorites"))
                Button {
                    studio.inspect(nil)
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }.keyboardShortcut(appearance.isOpen ? nil : .cancelAction).help(L("Close")).accessibilityLabel(
                    L("Close"))
            }.buttonStyle(.plain).font(.title3).padding(.bottom, 12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    summary
                    if !current.archived {
                        HStack(spacing: 8) {
                            Button {
                                if studio.saveDetail() { studio.open(current) }
                            } label: {
                                Label(L("Read"), systemImage: "book").font(.system(size: 12, weight: .semibold))
                                    .padding(.horizontal, 15).frame(height: 30).foregroundStyle(.white)
                                    .background(look.accent, in: look.controlShape)
                            }.buttonStyle(.plain).fixedSize()
                            DeliveryControl(book: current, beforeSend: { studio.saveDetail() })
                        }
                    }
                    Divider()
                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
                        field("Title", $draft.book.title)
                        field("Author", $draft.book.author)
                        field("Series", $draft.book.series)
                        field("Genre", $draft.book.genre)
                        field("Publisher", $draft.book.publisher)
                        field("Language", $draft.book.language)
                        field("ISBN", $draft.book.isbn)
                        field("Tags", $draft.book.tags)
                    }.textFieldStyle(.plain)
                    Text(L("Separate tags with commas")).font(.caption).foregroundStyle(.secondary)
                    if !current.archived { TagSuggestions(book: $draft.book, file: studio.vault.file(current)) }
                    Divider()
                    metadata
                }.padding(.horizontal, 2).padding(.vertical, 11)
            }
            Divider()
            HStack(spacing: 14) {
                Button {
                    studio.requestDetail(.trash)
                } label: {
                    Image(systemName: current.archived ? "arrow.uturn.backward" : "trash")
                }.help(L(current.archived ? "Restore" : "Move to trash"))
                    .accessibilityLabel(L(current.archived ? "Restore" : "Move to trash")).disabled(
                        studio.handlingDevice)
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([studio.vault.file(current)])
                } label: {
                    Image(systemName: "folder")
                }.help(L("Show in Finder")).accessibilityLabel(L("Show in Finder"))
                Spacer(minLength: 4)
                if draft.changed {
                    Button(L("Cancel")) {
                        draft.reset(to: current)
                        hint = nil
                    }.lineLimit(1)
                }
                Button {
                    studio.saveDetail()
                } label: {
                    Text(L("Save")).font(.headline).padding(.horizontal, 14).frame(height: 30)
                        .foregroundStyle(draft.changed ? Color.white : .secondary)
                        .background(draft.changed ? look.accent : Color.primary.opacity(0.06), in: look.controlShape)
                }.disabled(!draft.changed).keyboardShortcut("s")
            }.font(.body).buttonStyle(.plain).padding(.top, 12)
        }.padding(16)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: look.radius))
            .overlay(RoundedRectangle(cornerRadius: look.radius).strokeBorder(.primary.opacity(0.10)))
            .onDisappear {
                lookup?.cancel()
                looking = false
            }
            .alert(
                L("Apply changes?"),
                isPresented: Binding(get: { suggestion != nil }, set: { if !$0 { suggestion = nil } }),
                presenting: suggestion
            ) { result in
                Button(L("Apply")) {
                    draft.book.title = result.title
                    draft.book.author = result.author
                    draft.book.publisher = result.publisher
                    hint = nil
                }
                Button(L("Cancel"), role: .cancel) {}
            } message: { result in
                Text([result.title, result.author, result.publisher].joined(separator: "\n"))
            }
    }

    private var summary: some View {
        HStack(spacing: 14) {
            Button {
                changeCover()
            } label: {
                if let replacement = draft.replacement, let image = NSImage(data: replacement) {
                    Image(nsImage: image).resizable().scaledToFit().frame(width: 76, height: 114)
                } else {
                    Jacket(book: draft.book).frame(width: 76, height: 114)
                }
            }.buttonStyle(.plain).help(L("Change cover")).accessibilityLabel(L("Change cover"))
            VStack(alignment: .leading, spacing: 6) {
                Text(draft.book.title).font(.system(size: 17, weight: .semibold, design: look.typeface))
                    .lineLimit(3).help(draft.book.title)
                Text(draft.book.displayAuthor).lineLimit(2).foregroundStyle(.secondary)
                Text(current.format.uppercased()).font(.caption2.bold()).foregroundStyle(.secondary)
                Button {
                    changeCover()
                } label: {
                    Label(L("Change cover"), systemImage: "photo").font(.caption.weight(.medium))
                }.buttonStyle(.plain)
            }
        }
    }
    private func field(_ key: String, _ text: Binding<String>) -> some View {
        GridRow {
            Text(L(key)).font(.callout).foregroundStyle(.secondary).fixedSize()
            TextField(L(key), text: text).labelsHidden().padding(.horizontal, 8).frame(height: 26)
                .background(.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.primary.opacity(0.07)).allowsHitTesting(false))
        }
    }
    private func changeCover() {
        let dialog = NSOpenPanel()
        dialog.allowedContentTypes = [.png, .jpeg, .heic, .tiff]
        guard dialog.runModal() == .OK, let url = dialog.url else { return }
        do { draft.replacement = try Data(contentsOf: url) } catch { studio.issue = error.localizedDescription }
    }

    private var metadata: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button {
                    let source = draft.book
                    looking = true
                    hint = nil
                    lookup = Task {
                        defer { looking = false }
                        do {
                            let result = try await Discovery.suggestion(for: source)
                            if !Task.isCancelled && source == draft.book { suggestion = result }
                        } catch { if !Task.isCancelled { hint = error.localizedDescription } }
                    }
                } label: {
                    Label(L("Find metadata"), systemImage: "globe").font(.headline)
                }.buttonStyle(.plain).disabled(looking)
                if looking { ProgressView().controlSize(.small) }
            }
            if let hint { Text(hint).font(.caption).foregroundStyle(.orange) }
            Text(L("Only the ISBN or the title and author are shared with Open Library when you search."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
