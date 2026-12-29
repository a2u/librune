import AppKit
import SwiftUI

let languages = [("en", "English"), ("de", "Deutsch"), ("fr", "Français"), ("ru", "Русский"), ("uk", "Українська")]
let previewMode = CommandLine.arguments.contains("--gallery")

@main
struct LibruneMain: App {
    @StateObject private var studio: Studio
    @StateObject private var appearance = AppearanceModel()
    @NSApplicationDelegateAdaptor(Lifecycle.self) var lifecycle
    @AppStorage("papyroLocale") private var language = ""
    init() {
        let fm = FileManager.default
        do {
            let root =
                previewMode
                ? fm.temporaryDirectory.appendingPathComponent("librune-sample-" + UUID().uuidString)
                : try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                    // Keep the original data directory across the Librune rename.
                    .appendingPathComponent("PapyroNative")
            let model = try Studio(root: root, demo: previewMode)
            if previewMode, let dir = ProcessInfo.processInfo.environment["LIBRUNE_SAMPLES"] {
                for i in 0..<12 {
                    let path = URL(fileURLWithPath: dir).appendingPathComponent("\(i).epub")
                    var sample = try model.vault.ingest(path)
                    sample.created = Date(timeIntervalSinceNow: Double(-i) * 3600)
                    if i == 0 {
                        sample.opened = .now
                        sample.position = 1
                        sample.scroll = 0.25
                    }
                    if i == 1 || i == 3 { sample.favorite = true }
                    if i < 2 { sample.series = "Horizons" }
                    sample.genre = i.isMultiple(of: 2) ? "Fiction" : "Essays"
                    if i < 4 { sample.tags = "Night, Sea" }
                    model.library.volumes.append(sample)
                }
            }
            _studio = StateObject(wrappedValue: model)
        } catch {
            if previewMode { print(error) } else { NSAlert(error: error).runModal() }
            exit(1)
        }
    }
    var body: some Scene {
        Window("Librune", id: "collection") {
            ZStack {
                let welcoming = (language.isEmpty && !previewMode) || studio.previewWelcome
                if !welcoming && studio.reader == nil {
                    Panorama()
                } else {
                    CanvasBackground()
                }
                if welcoming {
                    Welcome()
                } else if let item = studio.reader {
                    ReadingDesk(item: item).id(item.id)
                } else {
                    Dashboard()
                }
            }
            .environmentObject(studio)
            .environmentObject(appearance)
            .environment(\.libraryStyle, appearance.visible)
            .preferredColorScheme(appearance.visible.scheme)
            .onChange(of: studio.reader?.id) { if studio.reader != nil { appearance.close() } }
            .environment(\.locale, Locale(identifier: language.isEmpty ? "en" : language))
            .task(id: studio.library.folders) {
                guard !language.isEmpty, !previewMode else { return }
                await studio.watchFolders()
            }
            .id(language)
            .frame(minWidth: 940, minHeight: 650)
            .tint(appearance.visible.accent)
            .alert(
                L("Librune"),
                isPresented: Binding(
                    get: { studio.issue != nil }, set: { if !$0 { studio.issue = nil } })
            ) {
                Button("OK") { studio.issue = nil }
            } message: {
                Text(studio.issue ?? "")
            }
            .confirmationDialog(
                L("Pair this Kindle?"),
                isPresented: Binding(get: { studio.candidate != nil }, set: { if !$0 { studio.candidate = nil } }),
                titleVisibility: .visible
            ) {
                if let kindle = studio.candidate {
                    Button(L("Pair")) { studio.pair(kindle) }
                }
                Button(L("Cancel"), role: .cancel) {}
            } message: {
                if let kindle = studio.candidate {
                    Text(kindle.name + (studio.pairingWillSend ? "\n" + L("Pending books will be sent to this device.") : ""))
                }
            }
            .onChange(of: language) {
                if !previewMode && languages.contains(where: { $0.0 == language }) {
                    UserDefaults.standard.set([language], forKey: "AppleLanguages")
                }
            }
            .task(id: language) {
                if previewMode {
                    await takePreview(studio, appearance)
                    return
                }
                guard !language.isEmpty else { return }
                let monitor = KindleMonitor { studio.usbChanged($0) }
                monitor.start()
                defer { monitor.stop() }
                while !Task.isCancelled {
                    studio.connect(.automatic)
                    do { try await Task.sleep(for: .seconds(12)) } catch { break }
                }
            }
        }
        .defaultSize(width: 1220, height: 816)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(L("Add books")) { studio.pick() }.keyboardShortcut("o").disabled(language.isEmpty)
                Button(L("Add folder")) { studio.pick(folder: true) }.keyboardShortcut(
                    "o", modifiers: [.command, .shift]
                ).disabled(language.isEmpty)
            }
            CommandGroup(after: .toolbar) {
                Button(L("Visual style")) { appearance.toggle() }.keyboardShortcut("y", modifiers: [.command, .shift])
                    .disabled(studio.reader != nil || language.isEmpty)
                ForEach(Desk.allCases, id: \.self) { tab in
                    Button(L(tab.rawValue)) {
                        studio.reader = nil
                        studio.desk = tab
                    }
                }
            }
        }
        Settings {
            Preferences().environmentObject(studio).environmentObject(appearance).id(language).tint(
                appearance.chosen.accent
            ).preferredColorScheme(appearance.chosen.scheme)
        }
    }
}

final class Lifecycle: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@MainActor func takePreview(_ model: Studio, _ appearance: AppearanceModel) async {
    guard model.demo, let out = ProcessInfo.processInfo.environment["LIBRUNE_OUTPUT"] else { return }
    let savedStyle = appearance.chosen
    appearance.choose(.pines)
    let savedMode = UserDefaults.standard.object(forKey: "showRows")
    UserDefaults.standard.set(false, forKey: "showRows")
    let samples = model.library.volumes
    guard samples.count >= 6 else {
        NSApp.terminate(nil)
        return
    }
    let testDevice = Kindle(name: "Demo", disk: nil, serial: "sample")
    model.device = testDevice
    model.library.kindleID = testDevice.id
    model.library.volumes[1].sent = .now
    model.library.volumes[2].sent = .now
    model.kindleFiles = ["Demo-" + samples[1].id.prefix(8) + ".kfx"]
    model.library.enqueue(samples[3].id)
    let example = URL(string: "https://www.gutenberg.org/ebooks.opds/")!
    func resize(_ width: CGFloat, _ height: CGFloat) {
        NSApp.windows.first(where: { $0.frame.width > 850 })?.setContentSize(NSSize(width: width, height: height))
    }
    resize(1220, 816)
    for (i, page) in [
        "library", "details", "notes", "kindle", "reader", "empty", "welcome", "catalog", "search", "results",
        "highlights",
        "rows", "small", "sent", "filtered", "inspector-small", "inspector-list", "style-inspector", "style-small",
        "style-orbit", "style-ink", "style-harvest", "style-arcade", "style-tide", "style-pines", "style-nuit",
        "style-kindle", "style-notes", "style-catalog", "style-play",
        "panorama-small", "panorama-orbit", "panorama-ink", "panorama-harvest", "panorama-arcade",
        "panorama-tide", "panorama-pines", "panorama-nuit",
    ].enumerated() {
        if i == 1 { model.inspect(model.library.volumes.first) }
        if i == 2 {
            model.detail = nil
            model.desk = .notes
        }
        if i == 3 { model.desk = .kindle }
        if i == 4, let sample = model.library.volumes.first { model.open(sample) }
        if i == 5 {
            model.reader = nil
            model.desk = .library
            model.library.volumes.removeAll()
        }
        if i == 6 { model.previewWelcome = true }
        if page == "catalog" {
            model.previewWelcome = false
            model.library.volumes = samples
            model.desk = .catalogs
            model.browser.pages = [
                CatalogPage(
                    url: example, title: "Project Gutenberg",
                    items: ["Popular", "Latest", "Random"].map {
                        Listing(title: $0, author: "", destination: example.appendingPathComponent($0))
                    })
            ]
        }
        if page == "search" { model.browser.query = L("Latest") }
        if page == "results" {
            resize(940, 650)
            model.browser.pages.append(
                CatalogPage(
                    url: example.appendingPathComponent("Latest"), title: L("Latest"),
                    items: samples.map {
                        Listing(
                            title: $0.title, author: $0.author, destination: example.appendingPathComponent($0.id),
                            format: "epub")
                    }))
        }
        if page == "highlights" {
            model.desk = .notes
            for (i, quote) in [
                "There is a path across the water when the sun is low.", "Every harbour has its own clock.",
                "By noon the letters had arrived.", "A new map for the city.",
                "A garden can begin with a single stone.",
            ].enumerated() {
                model.library.notes.append(
                    Excerpt(book: samples[i].id, source: samples[i].title, quote: quote, color: i))
            }
        }
        if page == "rows" {
            model.library.volumes[1].sent = .now
            model.library.volumes[2].sent = .now
            UserDefaults.standard.set(true, forKey: "showRows")
            model.desk = .library
        }
        if page == "small" { UserDefaults.standard.set(false, forKey: "showRows") }
        if page == "sent" { model.shelf = .delivered }
        if page == "filtered" {
            model.shelf = .all
            model.expandedCategories = [.author]
            model.writer = samples[0].author
        }
        if page == "inspector-small" {
            model.resetFilters()
            model.expandedCategories = []
            model.inspect(model.library.volumes[1])
        }
        if page == "inspector-list" {
            UserDefaults.standard.set(true, forKey: "showRows")
            model.inspect(model.library.volumes[3])
            model.detail?.book.title = "An unusually long title for a book on a small screen"
        }
        if page == "style-inspector" { appearance.choose(.tide) }
        if page == "style-small" {
            model.detail = nil
            model.desk = .notes
            UserDefaults.standard.set(false, forKey: "showRows")
            try? await Task.sleep(for: .milliseconds(150))
            model.desk = .library
            appearance.toggle()
        }
        if let style = LibraryStyle(rawValue: String(page.dropFirst(6))), page.hasPrefix("style-") {
            resize(1220, 816)
            appearance.choose(style)
        }
        if page == "style-kindle" {
            resize(940, 650)
            model.desk = .kindle
        }
        if page == "style-notes" { model.desk = .notes }
        if page == "style-catalog" { model.desk = .catalogs }
        if page == "style-play" {
            resize(1220, 816)
            model.desk = .library
            appearance.togglePlayback()
            try? await Task.sleep(for: .seconds(5))
        }
        if page == "panorama-small" {
            print("Final preview", appearance.visible.rawValue, "saved", appearance.chosen.rawValue)
            appearance.close()
            resize(940, 650)
            appearance.choose(.orbit)
        }
        if page.hasPrefix("panorama-"), let style = LibraryStyle(rawValue: String(page.dropFirst(9))) {
            resize(1320, 866)
            appearance.choose(style)
        }
        try? await Task.sleep(for: .milliseconds(700))
        let window = NSApp.windows.first(where: { $0.contentView != nil && $0.frame.width > 850 })
        guard let view = window?.contentView else { continue }
        view.layoutSubtreeIfNeeded()
        if let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try? bitmap.representation(using: .png, properties: [:])?.write(
                to: URL(fileURLWithPath: out).appendingPathComponent(page + ".png"))
        }
    }
    appearance.close()
    appearance.choose(savedStyle)
    UserDefaults.standard.set(savedMode, forKey: "showRows")
    if model.vault.root.lastPathComponent.hasPrefix("librune-sample-") {
        try? FileManager.default.removeItem(at: model.vault.root)
    }
    NSApp.terminate(nil)
}

extension Color {
    static let mango = Color(red: 1, green: 0.76, blue: 0.43)
}
extension View {
    func pane(_ radius: CGFloat = 18) -> some View {
        self.background(.thinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(
                    Color.primary.opacity(0.10), lineWidth: 1))
    }
    @ViewBuilder func action() -> some View {
        if #available(macOS 26, *) { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.borderedProminent) }
    }
}
struct CanvasBackground: View {
    @Environment(\.libraryStyle) private var look
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.colorScheme) var theme
    var body: some View {
        let dark = theme == .dark
        ZStack {
            look.paper
            StyleArtwork(style: look, thumbnail: true).opacity(dark ? 0.25 : 0.16)
                .mask(
                    LinearGradient(
                        colors: [.white, .white.opacity(0.08), .white.opacity(0.2)], startPoint: .topTrailing,
                        endPoint: .bottomLeading))
            LinearGradient(
                colors: [look.paper.opacity(0.1), look.paper.opacity(0.83), look.paper.opacity(0.62)],
                startPoint: .top, endPoint: .bottom)
        }.id(look).transition(.opacity).animation(reduced ? nil : .easeInOut(duration: 0.36), value: look)
            .ignoresSafeArea()
    }
}
struct LibruneBrand: View {
    @Environment(\.colorScheme) var theme
    let height: CGFloat
    private static let dark = Bundle.main.image(forResource: "Librune-on-dark")
    private static let light = Bundle.main.image(forResource: "Librune-on-light")

    var body: some View {
        Group {
            if let logo = theme == .dark ? Self.dark : Self.light {
                Image(nsImage: logo).resizable().scaledToFit().frame(width: height * 4, height: height)
            } else {
                Text("Librune").font(.system(size: height * 0.72, weight: .semibold, design: .serif))
            }
        }.fixedSize().accessibilityElement(children: .ignore).accessibilityLabel("Librune")
    }
}

struct Welcome: View {
    @Environment(\.libraryStyle) private var look
    @AppStorage("papyroLocale") var language = ""
    @State private var selected =
        languages.first { $0.0 == String((Locale.preferredLanguages.first ?? "en").prefix(2)) }?.0 ?? "en"
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                LibruneBrand(height: 71).environment(\.colorScheme, .dark)
                Text(word("A place for your books", selected)).font(.title3).foregroundStyle(.white.opacity(0.85))
                Spacer()
            }.padding(40).frame(width: 380, height: 426, alignment: .leading)
                .foregroundStyle(.white).background(Scenery()).clipped()
            VStack(alignment: .leading, spacing: 10) {
                Text(word("Choose a language", selected)).font(.title2.bold()).padding(.bottom, 12)
                ForEach(languages, id: \.0) { code, name in
                    Button {
                        selected = code
                    } label: {
                        HStack {
                            Text(name)
                            Spacer()
                            Image(systemName: code == selected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(code == selected ? look.accent : Color.secondary)
                        }
                        .padding(11).background(
                            code == selected ? look.accent.opacity(0.12) : .clear,
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Button {
                    language = selected
                } label: {
                    Text(word("Continue", selected)).frame(maxWidth: .infinity)
                }
                .keyboardShortcut(.defaultAction).controlSize(.large).action().padding(.top, 16)
            }.padding(34).frame(width: 344)
        }.pane(30).clipShape(RoundedRectangle(cornerRadius: 30)).shadow(color: .black.opacity(0.09), radius: 30, y: 15)
    }
}

struct Dashboard: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject private var appearance: AppearanceModel
    @Environment(\.accessibilityReduceMotion) private var reduced
    @EnvironmentObject var studio: Studio
    @Environment(\.openSettings) var settings
    @State private var over = false
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { area in
                let layout = PanoramaLayout(width: area.size.width)
                HStack(spacing: 12) {
                    LibruneBrand(height: 38).frame(width: 176, alignment: .leading)
                    Spacer(minLength: 0)
                    HStack(spacing: 2) {
                        ForEach(Desk.allCases, id: \.self) { page in
                            Button {
                                withAnimation(.easeOut(duration: 0.18)) { studio.desk = page }
                            } label: {
                                Label {
                                    Text(L(page.rawValue))
                                } icon: {
                                    Image(systemName: page.glyph)
                                        .overlay(alignment: .bottomTrailing) {
                                            if page == .kindle && studio.desk == .library {
                                                KindleIndicator(state: studio.kindleConnection)
                                                    .background(.regularMaterial, in: Circle().inset(by: -1))
                                                    .offset(x: 3, y: 2)
                                            }
                                        }
                                }
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1).minimumScaleFactor(0.86).padding(.horizontal, layout.tabPadding).frame(
                                    height: 34
                                )
                                .foregroundStyle(studio.desk == page ? Color.white : Color.primary)
                                .background(studio.desk == page ? look.accent : Color.clear, in: look.controlShape)
                                .contentShape(look.controlShape)
                            }.buttonStyle(.plain)
                                .help(page == .kindle ? studio.kindleStatusDescription : L(page.rawValue))
                                .accessibilityValue(page == .kindle ? studio.kindleStatusDescription : "")
                        }
                    }.padding(4).background(look == .ink ? Color.white.opacity(0.85) : .clear, in: look.controlShape)
                        .background(.regularMaterial, in: look.controlShape).overlay(
                            RoundedRectangle(cornerRadius: min(look.radius + 4, 21), style: .circular).strokeBorder(
                                .primary.opacity(0.15))
                        )
                        .offset(x: look == .nuit ? 0 : layout.tabOffset, y: look == .nuit ? 66 : 0)
                    Spacer(minLength: 0)
                    HStack(spacing: 9) {
                        Button {
                            appearance.toggle()
                        } label: {
                            Image(systemName: appearance.isOpen ? "paintpalette.fill" : "paintpalette").font(.title3)
                                .frame(width: 28, height: 30).contentShape(Rectangle())
                        }.buttonStyle(.plain).help(L("Visual style") + "  ⇧⌘Y").accessibilityLabel(L("Visual style"))
                        Button {
                            settings()
                        } label: {
                            Image(systemName: "gearshape").font(.title3).frame(width: 28, height: 30).contentShape(
                                Rectangle())
                        }
                        .buttonStyle(.plain).help(L("Settings")).accessibilityLabel(L("Settings"))
                        Menu {
                            Button(L("Add books")) { studio.pick() }
                            Button(L("Add folder")) { studio.pick(folder: true) }
                        } label: {
                            Label(L("Import"), systemImage: "plus")
                        }
                        .menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
                        .tint(.white).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 34).background(
                            look.accent, in: look.controlShape
                        ).disabled(studio.isBusy)
                    }.frame(width: 176, alignment: .trailing)
                }.padding(.horizontal, 30)
            }.frame(height: look == .nuit ? 190 : 99, alignment: .top).padding(.top, 18)
            Group {
                switch studio.desk {
                case .library: LibraryScreen()
                case .notes: Notebook()
                case .kindle: KindleDesk()
                case .catalogs: CatalogDesk(browser: studio.browser)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            if appearance.isOpen {
                StyleDock(model: appearance).padding(.top, 8).padding(.bottom, 12).transition(.opacity)
            }
        }
        .animation(reduced ? nil : .easeInOut(duration: 0.18), value: appearance.isOpen)
        .overlay(alignment: .bottom) {
            if let message = studio.activity ?? studio.message {
                HStack {
                    if studio.activity != nil { ProgressView().controlSize(.small) }
                    Text(message).lineLimit(2)
                }.padding(.horizontal, 18).padding(.vertical, 12).pane(22).padding(
                    .bottom, appearance.isOpen ? 154 : 20
                ).allowsHitTesting(false)
            }
        }
        .overlay {
            if over {
                RoundedRectangle(cornerRadius: 24).stroke(look.accent, lineWidth: 4).padding(6).allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard !studio.isBusy, urls.allSatisfy(\.isFileURL) else { return false }
            studio.load(urls)
            return true
        } isTargeted: {
            over = $0
        }
    }
}
