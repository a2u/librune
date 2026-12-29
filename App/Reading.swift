import PDFKit
import SwiftUI
import WebKit

enum Pages {
    static func spans(_ text: String) -> [String] {
        var result: [String] = []
        var chunk = ""
        for paragraph in text.components(separatedBy: "\n") {
            if chunk.utf8.count > 6500 {
                result.append(chunk)
                chunk = ""
            }
            chunk += paragraph + "\n"
        }
        if !chunk.isEmpty { result.append(chunk) }
        return result
    }
    static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
    static func html(book: PackageBook, index: Int) throws -> String {
        let path = book.pages[index]
        let document = try PackageBook.document(book.archive.read(path))
        guard let body = try document.nodes(forXPath: "//*[local-name()='body']").first else {
            throw Failure(L("Cannot read this file"))
        }
        // Build a new, inert DOM. No style sheets, executable elements, linked resources or forms.
        let allowed: Set<String> = [
            "p", "em", "b", "strong", "i", "br", "hr", "h1", "h2", "h3", "h4", "ol", "ul", "li", "table", "tbody", "tr",
            "td", "th", "sup", "sub", "pre", "code", "div", "section", "figure", "figcaption", "blockquote",
        ]
        var budget = 32_000_000
        func render(_ n: XMLNode, depth: Int) -> String {
            if depth > 80 { return "" }
            if n.kind == .text { return escape(n.stringValue ?? "") }
            guard let e = n as? XMLElement, let tag = e.localName?.lowercased(),
                !["script", "style", "iframe", "embed", "object"].contains(tag)
            else { return "" }
            if tag == "img" || tag == "image" {
                guard
                    let src = (e.attributes ?? []).first(where: { ["src", "href"].contains($0.localName ?? "") })?
                        .stringValue,
                    let image = try? book.archive.read(PackageBook.path(src, relativeTo: path), max: budget)
                else { return "" }
                budget -= image.count
                let mime =
                    src.lowercased().hasSuffix(".png") ? "png" : src.lowercased().hasSuffix(".gif") ? "gif" : "jpeg"
                return "<img src='data:image/\(mime);base64,\(image.base64EncodedString())'>"
            }
            if tag == "br" || tag == "hr" { return "<\(tag)>" }
            let text = (e.children ?? []).map { render($0, depth: depth + 1) }.joined()
            return allowed.contains(tag) ? "<\(tag)>" + text + "</\(tag)>" : text
        }
        return render(body, depth: 0)
    }
}

@MainActor final class ReadingSession: NSObject, ObservableObject, WKNavigationDelegate {
    let web: WKWebView
    let pdf = PDFView()
    @Published var index = 0
    @Published var names: [String] = []
    @Published var error: String?
    @Published var loaded = false
    var epub: PackageBook?
    var text = [String]()
    var item: Volume?
    var isPDF: Bool { pdf.document != nil }
    var saved = 0.0
    var marks: [Excerpt] = []
    var visibleIndex = -1
    var size = 21.0
    var sepia = false

    override init() {
        let cfg = WKWebViewConfiguration()
        cfg.defaultWebpagePreferences.allowsContentJavaScript = false
        cfg.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: .zero, configuration: cfg)
        super.init()
        web.navigationDelegate = self
        web.underPageBackgroundColor = .clear
        pdf.autoScales = true
        pdf.displayMode = .singlePage
        pdf.displaysPageBreaks = false
        pdf.backgroundColor = .clear
    }
    func start(_ book: Volume, vault: Vault) async {
        item = book
        do {
            if book.format == "pdf" {
                guard let document = PDFDocument(url: vault.file(book)), !document.isLocked else {
                    throw Failure(L("Cannot read this file"))
                }
                pdf.document = document
                names = (0..<document.pageCount).map { L("Page") + " \($0+1)" }
            } else if book.format == "epub" {
                epub = try PackageBook(vault.file(book))
                names = (epub?.pages ?? []).enumerated().map { n, path in
                    "\(n+1)   " + (path as NSString).lastPathComponent.components(separatedBy: ".").first!
                }
            } else {
                text = try await Task.detached { Pages.spans(try vault.plainText(book)) }.value
                names = text.indices.map { L("Part") + " \($0+1)" }
            }
            guard !names.isEmpty else { throw Failure(L("Cannot read this file")) }
            index = min(names.count - 1, max(0, book.position))
            saved = book.scroll ?? 0
            loaded = true
        } catch { self.error = error.localizedDescription }
    }
    func style() {
        let bg = sepia ? "#f5e9d1" : "light-dark(#fff,#1e1e1e)"
        let fg = sepia ? "#392b23" : "light-dark(#24202a,#ede8e4)"
        web.evaluateJavaScript(
            "document.body.style.fontSize='\(size)px';document.body.style.backgroundColor='\(bg)';document.body.style.color='\(fg)'"
        )
    }
    func render(_ page: Int, highlights: [Excerpt]) {
        guard loaded, names.indices.contains(page) else { return }
        error = nil
        visibleIndex = page
        let actual = highlights.filter { $0.page == page && !$0.quote.isEmpty }
        marks = actual
        if let pdfPage = pdf.document?.page(at: page) {
            for annotation in pdfPage.annotations
            where ["Librune", "Listral", "PapyroNative"].contains(annotation.userName ?? "") {
                pdfPage.removeAnnotation(annotation)
            }
            for mark in actual {
                let found = ((pdfPage.string ?? "") as NSString).range(of: mark.quote)
                guard found.location != NSNotFound, let selection = pdfPage.selection(for: found) else { continue }
                for line in selection.selectionsByLine() {
                    let highlight = PDFAnnotation(
                        bounds: line.bounds(for: pdfPage), forType: .highlight, withProperties: nil)
                    highlight.userName = "Librune"
                    highlight.color = NSColor(colors.indices.contains(mark.color) ? colors[mark.color] : .orange)
                    pdfPage.addAnnotation(highlight)
                }
            }
            pdf.go(to: pdfPage)
            return
        }
        do {
            let contents =
                try epub.map { try Pages.html(book: $0, index: page) } ?? "<div style='white-space:pre-wrap'>"
                + Pages.escape(text[page]) + "</div>"
            let shell = """
                <!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
                <style>:root{color-scheme:light dark}body{font: \(size)px/1.66 Georgia,serif;padding:2em 3em 5em;margin:0 auto;overflow-wrap:anywhere;max-width:36em} img{max-width:100%;height:auto}p{margin:.65em 0} h1,h2{line-height:1.2} blockquote{margin:1em;border-left:3px solid #9682ef;padding-left:1em}mark{color:#211928;border-radius:3px}pre{white-space:pre-wrap}</style>
                <body>\(contents)</body>
                """
            web.loadHTMLString(shell, baseURL: nil)
        } catch { self.error = error.localizedDescription }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        style()
        let ink = ["#ffda82", "#89e5bb", "#83d9ef", "#ffb5ce", "#cdb4fa"]
        let args = marks.map { [$0.quote, ink.indices.contains($0.color) ? ink[$0.color] : ink[0]] }
        web.callAsyncJavaScript(
            """
            for(const [text,paint] of marks){
              const walk=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT);
              let node;
              while(node=walk.nextNode()){
                const pos=node.data.indexOf(text);
                if(pos<0 || node.parentElement.tagName==='MARK') continue;
                const r=new Range();r.setStart(node,pos);r.setEnd(node,pos+text.length);
                const el=document.createElement('mark');el.style.background=paint;r.surroundContents(el);break;
              }
            }
            window.scrollTo(0,Math.max(0,document.documentElement.scrollHeight-innerHeight)*fraction);
            """, arguments: ["marks": args, "fraction": saved], in: nil, in: .defaultClient, completionHandler: nil)
    }
    func selection() async -> String {
        if isPDF { return pdf.currentSelection?.string ?? "" }
        return (try? await web.evaluateJavaScript("getSelection().toString()") as? String) ?? ""
    }
    func fraction() async -> Double {
        guard !isPDF else { return 0 }
        return
            (try? await web.evaluateJavaScript(
                "window.scrollY/Math.max(1,document.documentElement.scrollHeight-innerHeight)") as? Double) ?? 0
    }
}
private struct Surface: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private struct ReadingButton: ButtonStyle {
    @Environment(\.libraryStyle) private var look
    @Environment(\.isEnabled) private var enabled
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 14, weight: .medium))
            .frame(width: 34, height: 34)
            .foregroundStyle(selected ? Color.white : .primary)
            .background(
                selected ? look.accent : Color.primary.opacity(configuration.isPressed ? 0.17 : 0.075),
                in: look.controlShape
            )
            .contentShape(look.controlShape)
            .opacity(enabled ? 1 : 0.4)
    }
}

struct ReadingDesk: View {
    @EnvironmentObject var studio: Studio
    let item: Volume
    @StateObject private var engine = ReadingSession()
    @State private var draft: Excerpt?
    @State private var side = false
    @State private var query = ""
    var annotations: [Excerpt] { studio.library.notes.filter { $0.book == item.id } }
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                Button {
                    Task {
                        await persist()
                        studio.reader = nil
                    }
                } label: {
                    Pill(title: L("Library"), icon: "chevron.left")
                }.buttonStyle(.plain)
                    .keyboardShortcut(.escape, modifiers: [])
                Button {
                    side.toggle()
                } label: {
                    Image(systemName: "sidebar.left")
                }.buttonStyle(ReadingButton(selected: side)).help(L("Notebook")).accessibilityLabel(L("Notebook"))
                Text(item.title).font(.headline).lineLimit(1).help(item.title)
                Spacer()
                SearchBox(title: L("Find"), text: $query, maxWidth: 214).onSubmit { find() }
                Button {
                    if engine.isPDF {
                        engine.pdf.zoomOut(nil)
                    } else {
                        studio.library.readingSize = max(14, studio.library.readingSize - 1)
                    }
                } label: {
                    Text("A−")
                }.buttonStyle(ReadingButton()).disabled(!engine.isPDF && studio.library.readingSize <= 14).help(
                    L("Zoom out")
                ).accessibilityLabel(L("Zoom out"))
                Button {
                    if engine.isPDF {
                        engine.pdf.zoomIn(nil)
                    } else {
                        studio.library.readingSize = min(34, studio.library.readingSize + 1)
                    }
                } label: {
                    Text("A+")
                }.buttonStyle(ReadingButton()).disabled(!engine.isPDF && studio.library.readingSize >= 34).help(
                    L("Zoom in")
                ).accessibilityLabel(L("Zoom in"))
                if !engine.isPDF {
                    Button {
                        studio.library.sepia.toggle()
                    } label: {
                        Image(systemName: "circle.lefthalf.filled")
                    }.buttonStyle(ReadingButton(selected: studio.library.sepia)).help(L("Sepia")).accessibilityLabel(
                        L("Sepia"))
                }
                Button {
                    Task {
                        draft = Excerpt(
                            book: item.id, source: item.title, quote: await engine.selection(), page: engine.index)
                    }
                } label: {
                    Pill(title: L("New note"), icon: "highlighter", prominent: true)
                }.buttonStyle(.plain).keyboardShortcut("h", modifiers: [.command, .shift])
            }.padding(.horizontal, 24).padding(.top, 18)
            HStack(spacing: 12) {
                if side {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L("Notebook")).font(.headline)
                            ForEach(annotations) { entry in
                                Button {
                                    if let page = entry.page, engine.names.indices.contains(page) {
                                        engine.index = page
                                    }
                                    draft = entry
                                } label: {
                                    Text(entry.quote.isEmpty ? entry.comment : entry.quote).lineLimit(4)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(10).pane()
                                }.buttonStyle(.plain)
                            }
                            Divider()
                            ForEach(engine.names.indices, id: \.self) { i in
                                Button(engine.names[i]) { engine.index = i }.buttonStyle(.plain).lineLimit(1)
                            }
                        }.padding(16)
                    }.frame(width: 230).pane()
                }
                Group {
                    if let message = engine.error {
                        Text(message).padding()
                    } else if !engine.loaded {
                        ProgressView()
                    } else if engine.isPDF {
                        Surface(view: engine.pdf)
                    } else {
                        Surface(view: engine.web)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        studio.library.sepia && !engine.isPDF
                            ? Color(red: 0.96, green: 0.91, blue: 0.82) : Color(nsColor: .textBackgroundColor)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            }.padding(.horizontal, 20)
            HStack(spacing: 14) {
                Button {
                    engine.index -= 1
                } label: {
                    Image(systemName: "chevron.left")
                }.buttonStyle(ReadingButton()).disabled(engine.index == 0).accessibilityLabel(L("Previous")).help(
                    L("Previous"))
                Text("\(engine.index+1) / \(engine.names.count)").monospacedDigit()
                if engine.names.count > 1 {
                    Slider(
                        value: Binding(get: { Double(engine.index) }, set: { engine.index = Int($0) }),
                        in: 0...Double(engine.names.count - 1), step: 1
                    ).frame(maxWidth: 360).accessibilityLabel(L("Reading position"))
                }
                Button {
                    engine.index += 1
                } label: {
                    Image(systemName: "chevron.right")
                }.buttonStyle(ReadingButton()).disabled(engine.index + 1 >= engine.names.count).accessibilityLabel(
                    L("Next")
                ).help(L("Next"))
            }.padding(.bottom, 14)
        }
        .sheet(item: $draft) { note in NotePad(note: note) }
        .task {
            await engine.start(item, vault: studio.vault)
            updateStyle()
            engine.render(engine.index, highlights: annotations)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if !Task.isCancelled && engine.loaded { await persist() }
            }
        }
        .onChange(of: studio.library.readingSize) { updateStyle() }
        .onChange(of: studio.library.sepia) { updateStyle() }
        .onChange(of: engine.index) {
            if engine.index != engine.visibleIndex && engine.loaded {
                engine.saved = 0
                engine.render(engine.index, highlights: annotations)
                studio.mutate(item.id) {
                    $0.position = engine.index
                    $0.scroll = 0
                    $0.length = engine.names.count
                }
            }
        }
        .onChange(of: annotations) {
            Task {
                engine.saved = await engine.fraction()
                engine.render(engine.index, highlights: annotations)
            }
        }
    }
    func updateStyle() {
        engine.size = studio.library.readingSize
        engine.sepia = studio.library.sepia
        if engine.loaded && !engine.isPDF { engine.style() }
    }
    func persist() async {
        guard engine.loaded else { return }
        let fraction = await engine.fraction()
        studio.mutate(item.id) {
            $0.position = engine.index
            $0.length = engine.names.count
            $0.scroll = fraction
        }
    }
    func find() {
        guard !query.isEmpty else { return }
        if engine.isPDF,
            let selection = engine.pdf.document?.findString(
                query, fromSelection: engine.pdf.currentSelection, withOptions: [.caseInsensitive])
        {
            if let p = selection.pages.first, let document = engine.pdf.document {
                engine.index = document.index(for: p)
            }
            engine.pdf.setCurrentSelection(selection, animate: true)
            engine.pdf.go(to: selection)
        } else if !engine.isPDF {
            engine.web.find(query, configuration: WKFindConfiguration()) { _ in }
        }
    }
}
