import SwiftUI
import UniformTypeIdentifiers

let colors: [Color] = [
    Color(red: 1, green: 0.79, blue: 0.27), Color(red: 0.26, green: 0.84, blue: 0.66),
    Color(red: 0.34, green: 0.73, blue: 1), Color(red: 1, green: 0.46, blue: 0.65),
    Color(red: 0.70, green: 0.54, blue: 1),
]

extension Excerpt {
    func matches(shade: Int, query: String) -> Bool {
        guard shade == -1 || color == shade else { return false }
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty
            || [quote, displaySource, topic, comment].joined(separator: " ").localizedStandardContains(term)
    }
}

struct Notebook: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject var studio: Studio
    @State private var query = ""
    @State private var draft: Excerpt?
    @State private var shade = -1
    var entries: [Excerpt] {
        studio.library.notes.filter { $0.matches(shade: shade, query: query) }
    }

    var body: some View {
        let matches = entries
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Text(L("Notebook")).font(.system(size: 26, weight: .medium, design: look.typeface))
                Text("\(matches.count)").font(.headline.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                SearchBox(title: L("Search notes"), text: $query)
                Button {
                    draft = Excerpt(source: "Librune", quote: "", color: max(0, shade))
                } label: {
                    Pill(title: L("New note"), icon: "plus", prominent: true)
                }.buttonStyle(.plain)
            }
            HStack(spacing: 12) {
                Button {
                    shade = -1
                } label: {
                    Text(L("All colors")).font(.system(size: 13, weight: .medium)).padding(.horizontal, 13).frame(
                        height: 30
                    )
                    .foregroundStyle(shade == -1 ? Color.white : Color.primary)
                    .background(shade == -1 ? look.accent : Color.primary.opacity(0.06), in: look.controlShape)
                }.buttonStyle(.plain)
                Swatches(selection: $shade, toggle: true)
                Spacer()
                if !studio.library.notes.isEmpty { importNotes }
                exports(matches)
            }
            Divider()
            if matches.isEmpty {
                VStack(spacing: 16) {
                    HStack(spacing: -10) {
                        ForEach(colors.indices, id: \.self) { i in
                            let angle = Double(i - 2)
                            RoundedRectangle(cornerRadius: 6).fill(colors[i].gradient).frame(width: 31, height: 47)
                                .overlay(alignment: .top) {
                                    VStack(spacing: 4) {
                                        Capsule().frame(width: 18, height: 2)
                                        Capsule().frame(width: 13, height: 2)
                                    }.foregroundStyle(.black.opacity(0.26)).padding(.top, 10)
                                }
                                .shadow(color: .black.opacity(0.15), radius: 3)
                                .rotationEffect(.degrees(angle * 13)).offset(y: angle * angle * 2)
                        }
                    }.padding(.bottom, 12).accessibilityHidden(true)
                    if studio.library.notes.isEmpty {
                        Text(L("No notes")).font(.title2.bold())
                        Text(L("Select a passage while reading or import notes from your Kindle."))
                            .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 355)
                        importNotes
                    } else {
                        Text(L("No results")).font(.title2.bold())
                        Button(L("Reset filters")) {
                            query = ""
                            shade = -1
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.bottom, 12)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 296), spacing: 16, alignment: .top)], spacing: 16) {
                        ForEach(matches) { note in
                            let color = colors.indices.contains(note.color) ? colors[note.color] : .orange
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Circle().fill(color).frame(width: 10, height: 10)
                                    Text(note.displaySource).font(.headline).lineLimit(1)
                                    Spacer()
                                    Button {
                                        draft = note
                                    } label: {
                                        Image(systemName: "pencil").frame(width: 26, height: 26).background(
                                            .primary.opacity(0.07), in: Circle())
                                    }.buttonStyle(.plain).accessibilityLabel(L("Edit note"))
                                }
                                if !note.quote.isEmpty {
                                    Text(note.quote).font(.system(size: 18, design: .serif)).lineSpacing(3)
                                        .textSelection(.enabled)
                                }
                                if !note.comment.isEmpty { Text(note.comment).textSelection(.enabled) }
                                HStack {
                                    Text(note.date, style: .date).foregroundStyle(.secondary)
                                    if !note.topic.isEmpty { Text("#" + note.topic).lineLimit(1) }
                                    Spacer()
                                    if let book = studio.library.volumes.first(where: { $0.id == note.book }) {
                                        Button(L("Read")) {
                                            if let page = note.page { studio.mutate(book.id) { $0.position = page } }
                                            studio.open(book)
                                        }
                                    }
                                }.font(.caption)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
                                .background(
                                    color.opacity(0.105), in: RoundedRectangle(cornerRadius: min(look.radius, 16))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: min(look.radius, 16)).strokeBorder(
                                        color.opacity(0.25)))
                        }
                    }.padding(2)
                }
            }
        }.padding(.horizontal, 30).padding(.bottom, 20)
            .sheet(item: $draft) { note in NotePad(note: note) }
    }
    private var importNotes: some View {
        Button {
            studio.connect(.importNotes)
        } label: {
            Pill(title: L("Import Kindle notes"), icon: "square.and.arrow.down")
        }.buttonStyle(.plain).disabled(studio.isBusy)
    }
    private func exports(_ entries: [Excerpt]) -> some View {

        Menu {
            Button(L("Copy")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(
                    entries.map(\.markdown).joined(separator: "\n\n"), forType: .string)
            }
            Button("Markdown…") {
                let dialog = NSSavePanel()
                dialog.nameFieldStringValue = "Librune.md"
                if dialog.runModal() == .OK, let url = dialog.url {
                    do {
                        try entries.map(\.markdown).joined(separator: "\n\n").write(
                            to: url, atomically: true, encoding: .utf8)
                    } catch { studio.issue = error.localizedDescription }
                }
            }
        } label: {
            Label(L("Export"), systemImage: "square.and.arrow.up")
        }
        .menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize().tint(.primary).padding(.horizontal, 12).frame(
            height: 34
        ).background(.primary.opacity(0.08), in: look.controlShape).disabled(entries.isEmpty)
    }
}

private struct Swatches: View {
    @Binding var selection: Int
    var toggle = false
    let names = ["Yellow", "Mint", "Blue", "Pink", "Purple"]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(colors.indices, id: \.self) { i in
                let selected = selection == i
                Button {
                    selection = toggle && selected ? -1 : i
                } label: {
                    Circle().fill(colors[i]).frame(width: 20, height: 20)
                        .overlay {
                            if selected { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.black) }
                        }
                        .frame(width: 29, height: 29)
                        .overlay(Circle().strokeBorder(selected ? colors[i] : .clear, lineWidth: 2))
                        .contentShape(Circle())
                }.buttonStyle(.plain).help(L(names[i])).accessibilityLabel(L(names[i]))
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct NotePad: View {
    @EnvironmentObject var studio: Studio
    @Environment(\.dismiss) var dismiss
    @State var note: Excerpt
    @State var deleting = false
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(note.displaySource).font(.title2.bold()).lineLimit(2)
            if !note.quote.isEmpty { ScrollView { Text(note.quote).textSelection(.enabled) }.frame(maxHeight: 116) }
            HStack {
                Swatches(selection: $note.color)
                TextField(L("Topic"), text: $note.topic).textFieldStyle(.roundedBorder)
            }
            TextEditor(text: $note.comment).font(.body).scrollContentBackground(.hidden).frame(height: 130).padding(12)
                .pane()
            HStack {
                if studio.library.notes.contains(where: { $0.id == note.id }) {
                    Button(L("Delete"), role: .destructive) { deleting = true }
                }
                Spacer()
                Button(L("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("Save")) {
                    studio.setNote(note)
                    dismiss()
                }.keyboardShortcut(.defaultAction).action()
                    .disabled(
                        note.quote.isEmpty && note.comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.frame(width: 430).padding(24).background(CanvasBackground())
            .confirmationDialog(L("Delete this note?"), isPresented: $deleting) {
                Button(L("Delete"), role: .destructive) {
                    studio.library.notes.removeAll { $0.id == note.id }
                    dismiss()
                }
            }
    }
}
