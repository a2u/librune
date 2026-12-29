import SwiftUI

struct Jacket: View {
    @EnvironmentObject var studio: Studio
    let book: Volume
    @State var image: NSImage?
    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
                } else {
                    let color = Color(
                        hue: Double(Int(book.id.prefix(2), radix: 16) ?? 0) / 255, saturation: 0.45, brightness: 0.62)
                    ZStack {
                        LinearGradient(
                            colors: [color, color.opacity(0.66), color], startPoint: .topLeading,
                            endPoint: .bottomTrailing)
                        Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1).padding(10)
                        VStack(spacing: 10) {
                            Text(book.title).font(
                                .system(size: geo.size.width * 0.13, weight: .semibold, design: .serif)
                            ).lineLimit(5)
                            Text(book.author).font(.system(size: geo.size.width * 0.075)).lineLimit(2)
                        }.foregroundStyle(.white).multilineTextAlignment(.center).padding(10)
                    }
                }
            }.frame(width: geo.size.width, height: geo.size.height)
        }.aspectRatio(2 / 3, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .shadow(color: .black.opacity(0.22), radius: 7, x: 2, y: 6)
            .task(id: book.id + String(studio.imageEpoch)) {
                let path = studio.vault.jacket(book.id)
                let bytes = await Task.detached { try? Data(contentsOf: path) }.value
                if !Task.isCancelled { image = bytes.flatMap(NSImage.init(data:)) }
            }
    }
}

struct LibraryScreen: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject var studio: Studio
    @AppStorage("showRows") var rows = false
    @AppStorage("librarySidebar") private var showSidebar = true
    @State var selected = Set<String>()
    @State private var multi = false
    @State private var lastInspected: String?
    var body: some View {
        let results = studio.libraryResults
        let items = results.books
        GeometryReader { geo in
            let editing = studio.detail != nil && !multi
            let inspectorWidth = min(366, max(306, geo.size.width * 0.285))
            let centerWidth = geo.size.width - 60 - (showSidebar ? 228 : 0) - (editing ? inspectorWidth + 18 : 0)
            HStack(alignment: .top, spacing: 18) {
                if showSidebar { LibrarySidebar(results: results).padding(.bottom, 22) }
                VStack(spacing: 21) {
                    controls(items, width: centerWidth)
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 18) {
                                if items.isEmpty {
                                    if studio.library.volumes.isEmpty && studio.shelf == .all && studio.filters.isEmpty
                                        && studio.search.isEmpty
                                    {
                                        Button {
                                            studio.pick(folder: true)
                                        } label: {
                                            VStack(spacing: 12) {
                                                Image(systemName: "folder.badge.plus").font(.system(size: 30))
                                                    .foregroundStyle(
                                                        look.accent)
                                                Text(L("Drop books or folders here")).font(.headline)
                                                Text("EPUB   ·   PDF   ·   AZW3   ·   MOBI   ·   KFX   ·   TXT").font(
                                                    .caption.monospaced()
                                                ).foregroundStyle(.secondary)
                                            }.frame(maxWidth: .infinity).padding(.vertical, 54).contentShape(
                                                Rectangle())
                                        }.buttonStyle(.plain)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 20).strokeBorder(
                                                    .secondary.opacity(0.35),
                                                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                                    } else {
                                        ContentUnavailableView {
                                            Label(L("No results"), systemImage: "magnifyingglass")
                                        } actions: {
                                            if !studio.search.isEmpty || !studio.filters.isEmpty {
                                                Button(L("Reset filters")) {
                                                    studio.search = ""
                                                    studio.resetFilters()
                                                }
                                            }
                                        }.frame(minHeight: 200)
                                    }
                                } else {
                                    LazyVGrid(
                                        columns: rows
                                            ? [GridItem(.flexible())]
                                            : [GridItem(.adaptive(minimum: 146, maximum: 220), spacing: 18)],
                                        alignment: .leading, spacing: rows ? 8 : 26
                                    ) {
                                        ForEach(items) { item in
                                            BookCell(
                                                book: item, rows: rows, picking: multi,
                                                checked: selected.contains(item.id), narrow: centerWidth < 460
                                            ) {
                                                if multi {
                                                    if selected.contains(item.id) {
                                                        selected.remove(item.id)
                                                    } else {
                                                        selected.insert(item.id)
                                                    }
                                                } else {
                                                    studio.inspect(item)
                                                }
                                            }
                                        }
                                    }
                                }
                            }.padding(.bottom, 60)
                        }.id(studio.shelf)
                            .task(id: studio.detail?.id) {
                                let focusedID = studio.detail?.id ?? lastInspected
                                lastInspected = studio.detail?.id
                                if let focusedID, items.contains(where: { $0.id == focusedID }) {
                                    await Task.yield()
                                    if !Task.isCancelled { proxy.scrollTo(focusedID) }
                                }
                            }
                    }
                }.frame(maxWidth: .infinity)
                if let draft = studio.detail, !multi {
                    BookInspector(draft: draft).id(draft.id).frame(width: inspectorWidth).padding(.bottom, 22)
                }
            }.padding(.horizontal, 30)
        }
        .alert(
            L("Save changes to this book?"),
            isPresented: Binding(get: { studio.pendingDetail != nil }, set: { if !$0 { studio.pendingDetail = nil } }),
            presenting: studio.pendingDetail
        ) { action in
            Button(L("Save")) { studio.resolveDetail(action, save: true) }
            Button(L("Discard changes"), role: .destructive) { studio.resolveDetail(action, save: false) }
            Button(L("Cancel"), role: .cancel) {}
        } message: { _ in
            Text(studio.detail?.book.title ?? "")
        }
        .onChange(of: items.map(\.id)) {
            if let draft = studio.detail, !draft.changed && !items.contains(where: { $0.id == draft.id }) {
                studio.inspect(nil)
            }
        }
        .onChange(of: studio.search) { studio.searchInside() }
        .onChange(of: studio.fulltext) { studio.searchInside() }
        .onChange(of: studio.shelf) { selected.removeAll() }
    }

    private func filter(_ key: String, _ property: KeyPath<Volume, String>, _ binding: Binding<String>) -> some View {
        let options = Set(studio.library.volumes.map { $0[keyPath: property] }.filter { !$0.isEmpty }).sorted()
        return Picker(L(key), selection: binding) {
            Text(L("All books")).tag("")
            ForEach(options, id: \.self) { Text($0).tag($0) }
        }.disabled(options.isEmpty)
    }
    private func controls(_ items: [Volume], width: CGFloat) -> some View {
        let compact = width < 610
        let tags = Set(studio.library.volumes.flatMap(\.tokens)).sorted()
        let visible = items.filter { selected.contains($0.id) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Button {
                    showSidebar.toggle()
                } label: {
                    Image(systemName: "sidebar.left").font(.title3).frame(width: 26, height: 32).contentShape(
                        Rectangle())
                }.buttonStyle(.plain).help(L(showSidebar ? "Hide sidebar" : "Show sidebar"))
                    .accessibilityLabel(L(showSidebar ? "Hide sidebar" : "Show sidebar"))
                    .keyboardShortcut("s", modifiers: [.command, .control])
                Text(L(studio.shelf.rawValue)).font(
                    .system(size: compact ? 25 : 32, weight: .semibold, design: look.typeface)
                )
                .lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
                Text("\(items.count)").font(.headline.monospacedDigit()).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if width >= 905 {
                    KindleQuickAccess()
                    SearchBox(title: L("Search books"), text: $studio.search, busy: studio.searchBusy)
                }
                Menu {
                    Toggle(L("Search inside books"), isOn: $studio.fulltext)
                    Picker(L("Sort"), selection: $studio.order) {
                        ForEach(Ordering.allCases, id: \.self) { Text(L($0.rawValue)) }
                    }
                    Picker(L("Format"), selection: $studio.format) {
                        Text(L("All formats")).tag("")
                        ForEach(Vault.formats.sorted(), id: \.self) { Text($0.uppercased()).tag($0) }
                    }
                    filter("Author", \.author, $studio.writer)
                    filter("Series", \.series, $studio.series)
                    filter("Genre", \.genre, $studio.genre)
                    Picker(L("Tags"), selection: $studio.tag) {
                        Text(L("All tags")).tag("")
                        ForEach(tags, id: \.self) { Text($0).tag($0) }
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }.menuStyle(.borderlessButton).tint(.primary).fixedSize().help(L("Sort and filter")).accessibilityLabel(
                    L("Sort and filter"))
                Button {
                    rows.toggle()
                } label: {
                    Image(systemName: rows ? "square.grid.2x2" : "list.bullet").frame(width: 26, height: 32)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).help(L(rows ? "Grid view" : "List view")).accessibilityLabel(
                    L(rows ? "Grid view" : "List view"))
                Button {
                    multi.toggle()
                    selected.removeAll()
                } label: {
                    if compact {
                        Image(systemName: multi ? "checkmark.circle.fill" : "checkmark.circle").font(.title3).frame(
                            width: 26, height: 32
                        ).contentShape(Rectangle()).help(L(multi ? "Done" : "Select")).accessibilityLabel(
                            L(multi ? "Done" : "Select"))
                    } else {
                        Pill(title: L(multi ? "Done" : "Select"), icon: "checkmark.circle", prominent: multi)
                    }
                }.buttonStyle(.plain).disabled(items.isEmpty && !multi)
            }
            if width < 905 {
                let layout = width < 420 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    KindleQuickAccess(compact: width < 540)
                    SearchBox(title: L("Search books"), text: $studio.search, busy: studio.searchBusy, maxWidth: .infinity)
                }
            }
            if !studio.filters.isEmpty {
                Button {
                    studio.resetFilters()
                } label: {
                    HStack {
                        Text(studio.filters.joined(separator: " · ")).lineLimit(1)
                        Image(systemName: "xmark.circle.fill")
                    }.padding(.horizontal, 12).frame(height: 28).background(
                        look.accent.opacity(0.16), in: look.controlShape)
                }.buttonStyle(.plain).help(L("Reset filters"))
            }
            if multi {
                HStack {
                    Button(L("Select all")) { selected = Set(items.map(\.id)) }
                    Text("\(visible.count)").monospacedDigit()
                    Spacer()
                    if studio.shelf != .archived {
                        Button(L("Send to Kindle")) {
                            studio.send(visible)
                            selected.removeAll()
                            multi = false
                        }.disabled(visible.isEmpty || studio.importing || studio.savingBackup)
                    }
                    Button(L(studio.shelf == .archived ? "Restore" : "Move to trash")) {
                        for item in visible { studio.library.trash(item.id, !item.archived) }
                        selected.removeAll()
                    }.disabled(visible.isEmpty || studio.handlingDevice)
                }
            }
        }
    }
}

struct BookCell: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject var studio: Studio
    let book: Volume
    var rows: Bool
    var picking: Bool
    var checked: Bool
    var narrow: Bool
    private var inspected: Bool { !picking && studio.detail?.id == book.id }
    let click: () -> Void
    @State private var hover = false
    var body: some View {
        let placement =
            rows && !narrow
            ? AnyLayout(HStackLayout(spacing: 18)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        placement {
            Button(action: click) {
                let layout =
                    rows
                    ? AnyLayout(HStackLayout(spacing: 18)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                layout {
                    ZStack {
                        if !rows {
                            RoundedRectangle(cornerRadius: look.radius).fill(look.accent.opacity(hover ? 0.13 : 0.055))
                            RoundedRectangle(cornerRadius: look.radius).strokeBorder(
                                inspected ? look.accent : Color.primary.opacity(0.06), lineWidth: inspected ? 2.5 : 1)
                        }
                        Jacket(book: book).frame(height: rows ? 64 : 166).scaleEffect(hover && !rows ? 1.035 : 1)
                            .animation(.easeOut(duration: 0.16), value: hover)
                    }.frame(width: rows ? 44 : nil, height: rows ? 64 : 190)
                        .overlay(alignment: .bottom) {
                            if book.opened != nil && book.progress > 0 {
                                GeometryReader { rect in
                                    Capsule().fill(look.highlight).frame(width: rect.size.width * min(1, book.progress))
                                }.frame(height: 3)
                                    .background(Color.primary.opacity(0.13), in: Capsule())
                                    .padding(.horizontal, rows ? 0 : 12)
                                    .offset(y: rows ? 6 : 0)
                                    .allowsHitTesting(false)
                            }
                        }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(book.title).font(.system(size: 14, weight: .semibold)).lineLimit(2)
                            .help(book.title)
                        Text(book.displayAuthor).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).help(
                            book.displayAuthor)
                        HStack(spacing: 6) {
                            Text(book.format.uppercased()).font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            if book.favorite { Image(systemName: "heart.fill").foregroundStyle(.pink) }
                        }.font(.caption)
                    }.frame(maxWidth: .infinity, minHeight: rows ? nil : 68, alignment: .topLeading)
                }
                .contentShape(Rectangle())
                .overlay(alignment: .topTrailing) {
                    if picking {
                        Image(systemName: checked ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(
                            look.accent
                        ).background(.regularMaterial, in: Circle()).padding(8)
                    }
                }
            }.buttonStyle(.plain).accessibilityAddTraits(inspected ? .isSelected : [])
                .accessibilityValue(
                    book.opened == nil ? "" : book.progress.formatted(.percent.precision(.fractionLength(0))))
            if !book.archived && !picking {
                DeliveryControl(book: book).frame(width: rows && !narrow ? 180 : nil)
            }
        }
        .padding(rows ? 9 : 0).background(
            rows ? Color.primary.opacity(hover ? 0.085 : 0.035) : .clear, in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay {
            if rows && inspected {
                RoundedRectangle(cornerRadius: 12).strokeBorder(look.accent, lineWidth: 2).allowsHitTesting(false)
            }
        }
        .onHover { hover = $0 }
        .contextMenu {
            if !book.archived {
                Button(L("Read")) { studio.open(book) }
                Button(L(book.sent == nil ? "Send to Kindle" : "Send again")) { studio.send([book]) }
                    .disabled(studio.sendingID == book.id || studio.importing || studio.savingBackup)
                Button(L("Favorites")) { studio.mutate(book.id) { $0.favorite.toggle() } }
            }
            Button(L("Show in Finder")) {
                NSWorkspace.shared.activateFileViewerSelecting([studio.vault.file(book)])
            }
            Divider()
            Button(L(book.archived ? "Restore" : "Move to trash")) { studio.library.trash(book.id, !book.archived) }
                .disabled(studio.handlingDevice)
        }
    }
}

struct DeliveryControl: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject var studio: Studio
    @Environment(\.colorScheme) var theme
    let book: Volume
    var beforeSend: () -> Bool = { true }
    private var present: Bool { studio.onKindle(book.id) }
    private var dateHint: String {
        var lines: [String] = []
        if present { lines.append(L("Last scan") + " · " + studio.lastScan.formatted()) }
        if let sent = book.sent { lines.append(L("Sent to Kindle") + " · " + sent.formatted()) }
        return lines.joined(separator: "\n")
    }
    @State private var hovering = false
    private func badge(_ key: String, _ symbol: String, _ tint: Color, suffix: String? = nil, passive: Bool = false)
        -> some View
    {
        HStack(spacing: 6) {
            Image(systemName: symbol)
            Text(L(key)).lineLimit(1).minimumScaleFactor(0.78)
            if let suffix { Image(systemName: suffix).font(.caption) }
        }.font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, passive ? 1 : 10).frame(maxWidth: .infinity).frame(height: 30)
            .foregroundStyle(tint).background(
                tint.opacity(passive ? 0 : hovering ? 0.21 : theme == .dark ? 0.13 : 0.09), in: look.controlShape
            )
            .contentShape(look.controlShape)
    }
    var body: some View {
        let queue = studio.library.outbox.first { $0.id == book.id }
        let green = theme == .dark ? Color.mint : Color(red: 0.03, green: 0.43, blue: 0.29)
        let ink = look.highlight
        let blocked = studio.importing || studio.savingBackup
        if studio.sendingID == book.id {
            badge("Sending", "arrow.up.circle.fill", ink)
        } else if let problem = queue?.issue {
            Button {
                if beforeSend() { studio.send([book]) }
            } label: {
                badge("Retry", "exclamationmark.triangle.fill", .red)
            }
            .buttonStyle(.plain).disabled(blocked).help(problem)
        } else if queue != nil {
            Button {
                studio.library.outbox.removeAll { $0.id == book.id }
            } label: {
                badge("Queued", "clock.fill", theme == .dark ? .mango : Color(rgb: 0x874719), suffix: "xmark")
            }.buttonStyle(.plain).help(L("Remove from queue")).accessibilityLabel(L("Remove from queue"))
        } else if present {
            badge(L("On Kindle") + " · " + studio.kindleFormats(book.id).joined(separator: "/"),
                  "checkmark.circle.fill", green, passive: true).help(dateHint)
        } else if book.sent != nil {
            HStack(spacing: 3) {
                badge("Sent to Kindle", "checkmark", green, passive: true).help(dateHint)
                Button {
                    if beforeSend() { studio.send([book]) }
                } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 27, height: 27).background(
                        .primary.opacity(0.09), in: Circle())
                }.buttonStyle(.plain).help(L("Send again")).accessibilityLabel(L("Send again")).disabled(blocked)
            }
        } else {
            Button {
                if beforeSend() { studio.send([book]) }
            } label: {
                badge("Send to Kindle", "paperplane.fill", ink)
            }
            .buttonStyle(.plain).disabled(blocked).onHover { hovering = $0 }
        }
    }
}
