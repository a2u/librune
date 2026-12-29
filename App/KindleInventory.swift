import SwiftUI

struct KindleQuickAccess: View {
    @EnvironmentObject private var studio: Studio
    @Environment(\.libraryStyle) private var look
    @State private var showing = false
    var compact = false

    var body: some View {
        let state = studio.kindleConnection
        let shape = RoundedRectangle(cornerRadius: min(look.radius, 12))
        HStack(spacing: 0) {
            Button {
                showing.toggle()
            } label: {
                HStack(spacing: 7) {
                    KindleIndicator(state: state)
                    Text("Kindle").fontWeight(.semibold)
                    if !compact { Text(L(state.rawValue)).foregroundStyle(.secondary) }
                    if studio.device != nil {
                        Text("\(studio.inventory.count)").font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.primary.opacity(0.10), in: Capsule())
                    }
                }
                .padding(.horizontal, 11).frame(height: 37).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(studio.kindleStatusDescription + "\n" + L("On Kindle"))
            .accessibilityLabel(studio.kindleStatusDescription)
            .accessibilityValue(String(studio.inventory.count))
            .popover(isPresented: $showing, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        KindleIndicator(state: studio.kindleConnection)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(studio.device?.name ?? studio.library.kindleName ?? "Kindle").font(.headline)
                            Text(
                                [L(studio.kindleConnection.rawValue), studio.device?.mode]
                                    .compactMap { $0 }.joined(separator: " · ")
                            ).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if studio.handlingDevice {
                            ProgressView().controlSize(.small)
                        } else {
                            Button(studio.device == nil ? L("Connect Kindle") : L("Refresh")) {
                                if studio.device == nil { showing = false }
                                studio.connect(.browse)
                            }.disabled(studio.isBusy)
                        }
                    }
                    if studio.device != nil {
                        Divider()
                        KindleInventoryView(inPopover: true)
                    } else {
                        Text(L("Connect and unlock your Kindle")).foregroundStyle(.secondary)
                    }
                }.padding(18).frame(width: 414)
            }
            Divider().frame(height: 19)
            Menu {
                Picker(L("EPUB format"), selection: $studio.library.preferred) {
                    Text("KFX").tag("kfx")
                    Text("AZW3").tag("azw3")
                }.pickerStyle(.inline)
            } label: {
                Text(studio.library.preferred.uppercased())
            }
            .menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
            .tint(look.highlight).foregroundStyle(look.highlight).padding(.horizontal, 10).frame(height: 37)
            .disabled(studio.handlingDevice).help(
                L("EPUB format") + " · " + L("Applies to the next send, including queued books.")
            )
            .accessibilityLabel(L("EPUB format")).accessibilityValue(studio.library.preferred.uppercased())
        }
        .font(.system(size: 13)).lineLimit(1).fixedSize()
        .background { StyleMaterial(shape: shape) }
        .overlay(shape.strokeBorder(.primary.opacity(0.12)).allowsHitTesting(false))
    }
}

struct KindleInventoryView: View {
    @EnvironmentObject private var studio: Studio
    @Environment(\.libraryStyle) private var look
    @State private var query = ""
    var inPopover = false

    var body: some View {
        let matches = studio.inventory.filter { $0.matches(query) }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("On Kindle")).font(inPopover ? .headline : .title2.bold())
                if studio.device != nil {
                    Text("\(studio.inventory.count)").monospacedDigit().foregroundStyle(.secondary)
                }
                Spacer()
                if inPopover && studio.device != nil && studio.lastScan != .distantPast {
                    Text(L("Last scan") + " · " + studio.lastScan.formatted(date: .omitted, time: .shortened))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if studio.device == nil {
                Text(L("Connect Kindle")).foregroundStyle(.secondary)
            } else if studio.inventory.isEmpty {
                Text(L(studio.handlingDevice ? "Looking for Kindle" : "No books found in documents."))
                    .foregroundStyle(.secondary)
            } else {
                SearchBox(title: L("Search books"), text: $query, maxWidth: .infinity)
                if matches.isEmpty {
                    Text(L("No results")).foregroundStyle(.secondary)
                } else if inPopover {
                    ScrollView { entries(matches) }.frame(height: min(290, CGFloat(matches.count) * 58))
                } else {
                    entries(matches)
                }
            }
        }
        .onChange(of: studio.device?.id) { query = "" }
    }

    private func entries(_ books: [KindleEntry]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(books) { entry in
                HStack(spacing: 11) {
                    Image(systemName: "book.closed").foregroundStyle(look.highlight)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.title).font(.body.weight(.medium)).lineLimit(1)
                        Text(entry.author.isEmpty ? "documents/" + entry.path : entry.author)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 4)
                    Text(entry.format).font(.caption.bold()).padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
                }.frame(height: 57).help(entry.title + "\ndocuments/" + entry.path)
                Divider()
            }
        }
    }
}
