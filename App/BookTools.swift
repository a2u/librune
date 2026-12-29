import SwiftUI
import UniformTypeIdentifiers

struct Preferences: View {
    @EnvironmentObject var appearance: AppearanceModel
    @EnvironmentObject var studio: Studio
    @AppStorage("papyroLocale") private var language = ""
    var body: some View {
        Form {
            Section(L("General")) {
                Picker(
                    L("Visual style"), selection: Binding(get: { appearance.chosen }, set: { appearance.choose($0) })
                ) {
                    ForEach(LibraryStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker(L("Language"), selection: $language) {
                    ForEach(languages, id: \.0) { code, name in Text(name).tag(code) }
                }
                HStack {
                    Text(L("Text size"))
                    Slider(value: $studio.library.readingSize, in: 14...34, step: 1)
                    Text("\(Int(studio.library.readingSize))")
                }
                Toggle(L("Sepia"), isOn: $studio.library.sepia)
            }
            Section("Kindle") { KindleSettings() }
            Section(L("Library")) {
                ForEach(studio.library.folders, id: \.self) { path in
                    HStack {
                        Text(path).truncationMode(.middle).lineLimit(1)
                        Spacer()
                        Button {
                            studio.library.folders.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                    }
                }
                HStack {
                    Button(L("Add folder")) { studio.pick(folder: true) }
                    Button(L("Rescan")) { studio.load(studio.library.folders.map { URL(fileURLWithPath: $0) }) }
                        .disabled(studio.library.folders.isEmpty)
                    Button(L("Show in Finder")) { NSWorkspace.shared.open(studio.vault.root) }
                }
                Text(L("New books in these folders and their subfolders are copied to the library automatically. Removing a folder stops future imports.")).font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(L("Backup")) {
                HStack {
                    Button(L("Export ZIP")) { studio.backup(restore: false) }
                    Button(L("Restore")) { studio.backup(restore: true) }
                }
                Text(L("Restore merges missing books and notes without replacing current entries.")).font(.caption)
                    .foregroundStyle(.secondary)
            }
        }.formStyle(.grouped).frame(width: 540, height: 640)
    }
}
struct KindleSettings: View {
    @EnvironmentObject var studio: Studio
    var body: some View {
        Picker(L("EPUB format"), selection: $studio.library.preferred) {
            Text("AZW3").tag("azw3")
            Text("KFX").tag("kfx")
        }.pickerStyle(.segmented).disabled(studio.handlingDevice)
        Text(L("KFX is newer. Both formats use the bundled boko converter on this Mac, including queued sends."))
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Toggle(L("Send queued books on reconnect"), isOn: $studio.library.automatic)
    }
}
struct KindleDesk: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject var studio: Studio
    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        Image(systemName: "ipad.gen1").font(.system(size: 40, weight: .light)).foregroundStyle(
                            look.highlight)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(studio.device?.name ?? studio.library.kindleName ?? "Kindle").font(.title3.bold())
                            if let device = studio.device {
                                Label(device.mode, systemImage: "checkmark.circle.fill").font(.callout.weight(.medium))
                                    .foregroundStyle(.green)
                            } else {
                                Label(L("Disconnected"), systemImage: "circle").foregroundStyle(.secondary)
                            }
                        }
                    }
                    if studio.device == nil {
                        Text(L("Connect and unlock your Kindle")).foregroundStyle(.secondary)
                    } else if studio.lastScan != .distantPast {
                        Text(L("Last scan") + " · " + studio.lastScan.formatted(date: .omitted, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        studio.connect(.refresh)
                    } label: {
                        Pill(
                            title: L(studio.device == nil ? "Connect Kindle" : "Refresh"),
                            icon: studio.device == nil ? "cable.connector" : "arrow.clockwise",
                            prominent: studio.device == nil)
                    }.buttonStyle(.plain)
                    Divider()
                    KindleSettings()
                    Divider()
                    Button(L("Import Kindle notes")) { studio.connect(.importNotes) }
                    if let device = studio.device {
                        Button(L("Disconnect")) {
                            do {
                                if let folder = device.disk {
                                    try NSWorkspace.shared.unmountAndEjectDevice(at: folder.deletingLastPathComponent())
                                }
                                studio.device = nil
                                studio.kindleFiles = []
                                studio.library.automatic = false
                            } catch { studio.issue = error.localizedDescription }
                        }
                    }
                    if studio.library.kindleID != nil {
                        Button(L("Forget Kindle")) {
                            studio.device = nil
                            studio.library.kindleID = nil
                            studio.library.kindleName = nil
                            studio.kindleFiles = []
                            studio.library.outbox = []
                        }.disabled(!studio.library.outbox.isEmpty)
                    }
                }.disabled(studio.handlingDevice).padding(22).frame(maxWidth: .infinity, alignment: .leading).pane(
                    look.radius)
            }.frame(width: 330)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L("Send queue")).font(.system(size: 26, weight: .medium, design: look.typeface))
                    if studio.library.outbox.isEmpty {
                        Text(L("Nothing queued")).foregroundStyle(.secondary).padding(.bottom, 22)
                    }
                    ForEach(studio.library.outbox) { entry in
                        if let book = studio.library.volumes.first(where: { $0.id == entry.id }) {
                            HStack {
                                Jacket(book: book).frame(width: 40, height: 60)
                                VStack(alignment: .leading) {
                                    Text(book.title).font(.headline)
                                    Text(
                                        entry.issue
                                            ?? (book.format == "epub"
                                                ? "EPUB → " + studio.library.preferred.uppercased()
                                                : book.format.uppercased())
                                    ).font(.caption).foregroundStyle(
                                        entry.issue == nil ? Color.secondary : Color.orange)
                                }
                                Spacer()
                                if entry.issue != nil {
                                    Button(L("Retry")) {
                                        studio.send([book])
                                    }
                                }
                                Button(L("Remove")) { studio.library.outbox.removeAll { $0.id == entry.id } }
                            }.padding(12).pane().disabled(studio.handlingDevice)
                        }
                    }
                    KindleInventoryView()
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(.horizontal, 30).padding(.bottom, 24)
    }
}
