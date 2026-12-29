import SwiftUI

extension Listing {
    var displayTitle: String {
        guard format == nil, ["Popular", "Latest", "Random"].contains(title) else { return title }
        return L(title)
    }
}

struct CatalogPage {
    var url: URL
    var title: String
    var items: [Listing] = []
    var query = ""
    var scrollID: URL?
    var visible: [Listing] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty
            ? items
            : items.filter {
                ([$0.title, $0.displayTitle, $0.author].joined(separator: " ")).localizedStandardContains(term)
            }
    }
}

@MainActor final class CatalogBrowser: ObservableObject {
    @Published var pages: [CatalogPage] = []
    @Published var loading = false
    @Published var problem: String?
    private var request: Task<Void, Never>?
    private var revision = 0
    var current: CatalogPage? { pages.last }
    var query: String {
        get { current?.query ?? "" }
        set { if !pages.isEmpty { pages[pages.count - 1].query = newValue } }
    }
    func back(to count: Int) {
        guard count >= 0, count < pages.count else { return }
        request?.cancel()
        revision += 1
        loading = false
        problem = nil
        pages.removeLast(pages.count - count)
    }
    func open(_ url: URL, title: String, root: Bool = false) {
        if root { back(to: 0) }
        pages.append(CatalogPage(url: url, title: title))
        reload()
    }
    func reload() {
        guard let url = current?.url else { return }
        request?.cancel()
        revision += 1
        let token = revision
        loading = true
        problem = nil
        request = Task { [weak self] in
            do {
                let data = try await Discovery.data(url)
                let items = try await Task.detached { try Discovery.listings(data, base: url) }.value
                guard let self, self.revision == token else { return }
                self.pages[self.pages.count - 1].items = items
                self.loading = false
            } catch {
                guard let self, self.revision == token else { return }
                self.problem = error.localizedDescription
                self.loading = false
            }
        }
    }
}

struct CatalogDesk: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject var studio: Studio
    @ObservedObject var browser: CatalogBrowser
    @State private var adding = false
    @State private var address = ""
    @State private var invalid: String?
    @State private var removing: String?
    @State private var hover: URL?
    private func name(_ link: String) -> String {
        guard let host = URL(string: link)?.host else { return link }
        if host == "www.gutenberg.org" { return "Project Gutenberg" }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
    private func source(_ link: String) -> some View {
        let active = browser.pages.first?.url.absoluteString == link
        return HStack(spacing: 4) {
            Button {
                if active {
                    browser.back(to: 1)
                } else if let url = try? Discovery.address(link) {
                    browser.open(url, title: name(link), root: true)
                }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "building.columns.fill").foregroundStyle(active ? Color.white : .secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(name(link)).font(.headline).lineLimit(1)
                        Text(
                            URL(string: link)?.host == "www.gutenberg.org"
                                ? "gutenberg.org" : URL(string: link)?.path ?? ""
                        ).font(.caption).opacity(0.7).lineLimit(1)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).contentShape(Rectangle())
            }.buttonStyle(.plain).help(link)
            Button {
                removing = link
            } label: {
                Image(systemName: "minus.circle").opacity(0.7).frame(width: 22, height: 32).contentShape(Rectangle())
            }.buttonStyle(.plain).help(L("Remove")).accessibilityLabel(L("Remove"))
        }.padding(.horizontal, 10).foregroundStyle(active ? Color.white : .primary)
            .background(active ? look.accent : Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 16) {
                Text(L("Catalogs")).font(.system(size: 26, weight: .medium, design: look.typeface)).frame(height: 38)
                ScrollView {
                    VStack(spacing: 6) { ForEach(studio.library.feeds, id: \.self) { source($0) } }
                }
                Button {
                    invalid = nil
                    adding = true
                } label: {
                    Pill(title: L("Add catalog"), icon: "plus")
                }.buttonStyle(.plain)
                    .popover(isPresented: $adding, arrowEdge: .top) { addForm }
            }.frame(width: 224)
            Divider()
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Button {
                        browser.back(to: browser.pages.count - 1)
                    } label: {
                        Image(systemName: "chevron.left").font(.headline).frame(width: 32, height: 32).background(
                            .primary.opacity(0.075), in: Circle())
                    }.buttonStyle(.plain).keyboardShortcut("[", modifiers: .command).help(L("Back")).accessibilityLabel(
                        L("Back")
                    ).disabled(
                        browser.pages.isEmpty)
                    Text(browser.pages.count == 1 ? L("Sections") : browser.current?.title ?? L("Sources")).font(
                        .title2.bold()
                    ).lineLimit(1).help(browser.current?.title ?? "")
                    Spacer(minLength: 0)
                    SearchBox(title: L("Search this page"), text: $browser.query).frame(maxWidth: 295)
                        .disabled(browser.current == nil)
                    Button {
                        browser.reload()
                    } label: {
                        Image(systemName: "arrow.clockwise").font(.title3).frame(width: 30, height: 30)
                    }.buttonStyle(.plain).keyboardShortcut("r").help(L("Refresh")).accessibilityLabel(L("Refresh"))
                        .disabled(
                            browser.current == nil || browser.loading)
                }.frame(height: 38)
                if browser.pages.count > 1 {
                    HStack(spacing: 8) {
                        ForEach(Array(browser.pages.dropLast().enumerated().suffix(3)), id: \.offset) { i, page in
                            Button {
                                browser.back(to: i + 1)
                            } label: {
                                Text(page.title).lineLimit(1)
                            }.buttonStyle(.plain).help(page.url.absoluteString)
                            Image(systemName: "chevron.right").font(.caption2)
                        }
                        Text(browser.current?.title ?? "").lineLimit(1)
                        Spacer()
                    }.foregroundStyle(.secondary)
                }
                Divider()
                results.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }.padding(.horizontal, 30).padding(.bottom, 26)
            .confirmationDialog(
                L("Remove"), isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                presenting: removing
            ) { link in
                Button(L("Remove") + " · " + name(link), role: .destructive) {
                    if browser.pages.first?.url.absoluteString == link { browser.back(to: 0) }
                    studio.library.feeds.removeAll { $0 == link }
                }
            }
    }
    private var addForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Add catalog")).font(.headline)
            TextField("https://…/opds", text: $address).textFieldStyle(.roundedBorder).controlSize(.large)
            if let invalid { Text(invalid).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button(L("Cancel")) { adding = false }.keyboardShortcut(.cancelAction)
                Button(L("Add catalog")) {
                    do {
                        let url = try Discovery.address(address.trimmingCharacters(in: .whitespacesAndNewlines))
                        if !studio.library.feeds.contains(url.absoluteString) {
                            studio.library.feeds.append(url.absoluteString)
                        }
                        address = ""
                        adding = false
                    } catch { invalid = error.localizedDescription }
                }.keyboardShortcut(.defaultAction).disabled(address.isEmpty)
            }
        }.frame(width: 330).padding(20)
    }

    @ViewBuilder private var results: some View {
        if browser.loading {
            ProgressView()
        } else if let problem = browser.problem {
            VStack(spacing: 14) {
                Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(.orange)
                Text(problem).multilineTextAlignment(.center)
                Button(L("Retry")) { browser.reload() }
            }
        } else if let page = browser.current {
            let items = page.visible
            if items.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                    Text(L("No results")).font(.headline)
                    if !page.query.isEmpty { Button(L("Clear search")) { browser.query = "" } }
                }
            } else {
                let folders = page.items.count <= 9 && page.items.allSatisfy { $0.format == nil && $0.author.isEmpty }
                ScrollView {
                    LazyVGrid(
                        columns: folders
                            ? Array(repeating: GridItem(.flexible(), spacing: 12), count: 3) : [GridItem(.flexible())],
                        spacing: folders ? 12 : 8
                    ) {
                        ForEach(items) { item in entry(item, tile: folders) }
                    }.scrollTargetLayout()
                }.id(page.url).scrollPosition(
                    id: Binding(
                        get: { browser.current?.scrollID },
                        set: { id in
                            if browser.current?.url == page.url, let id {
                                browser.pages[browser.pages.count - 1].scrollID = id
                            }
                        }))
            }
        } else {
            VStack(spacing: 18) {
                Image(systemName: "globe").font(.system(size: 44)).foregroundStyle(look.accent)
                Text(L("Public OPDS catalogs. Open a catalog to connect.")).foregroundStyle(.secondary)
            }
        }
    }
    private func decoration(_ item: Listing) -> (String, Color) {
        if item.format != nil { return ("book.closed.fill", .teal) }
        switch item.title {
        case "Popular": return ("flame.fill", .orange)
        case "Latest": return ("sparkles", .mint)
        case "Random": return ("shuffle", .purple)
        default: return ("folder.fill", .blue)
        }
    }
    private func entry(_ item: Listing, tile: Bool) -> some View {
        let (symbol, color) = decoration(item)
        let title = item.displayTitle
        return Button {
            if item.format == nil { browser.open(item.destination, title: title) } else { studio.download(item) }
        } label: {
            if tile {
                VStack(alignment: .leading, spacing: 22) {
                    HStack {
                        Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).foregroundStyle(color)
                            .frame(width: 40, height: 40).background(
                                color.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.headline).foregroundStyle(.secondary)
                    }
                    Text(title).font(.system(size: 16, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.8)
                }.frame(maxWidth: .infinity, minHeight: 90, alignment: .topLeading).padding(16)
                    .background(
                        color.opacity(hover == item.id ? 0.21 : 0.105),
                        in: RoundedRectangle(cornerRadius: min(look.radius, 16))
                    )
                    .overlay(RoundedRectangle(cornerRadius: min(look.radius, 16)).strokeBorder(color.opacity(0.24)))
                    .contentShape(Rectangle())
            } else {
                HStack(spacing: 14) {
                    Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(color)
                        .frame(width: 40, height: 40).background(
                            color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.system(size: 15, weight: .semibold)).lineLimit(2)
                        if !item.author.isEmpty { Text(item.author).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    Spacer()
                    if let format = item.format {
                        Text(format.uppercased()).font(.caption.bold()).foregroundStyle(.secondary)
                        Image(systemName: "arrow.down.circle.fill").font(.title2).foregroundStyle(.teal).help(
                            L("Add to library"))
                    } else {
                        Image(systemName: "chevron.right").font(.headline).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 16).padding(.vertical, 12)
                    .background(
                        Color.primary.opacity(hover == item.id ? 0.105 : 0.044), in: RoundedRectangle(cornerRadius: 15)
                    )
                    .contentShape(Rectangle())
            }
        }.buttonStyle(.plain).disabled(studio.isBusy && item.format != nil)
            .onHover { if $0 { hover = item.id } else if hover == item.id { hover = nil } }
    }
}
