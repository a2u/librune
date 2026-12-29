import SwiftUI

extension Shelf {
    var symbol: String {
        switch self {
        case .all: return "books.vertical.fill"
        case .reading: return "book.fill"
        case .favorites: return "heart.fill"
        case .recent: return "clock.fill"
        case .delivered: return "checkmark.circle.fill"
        case .waiting: return "paperplane.fill"
        case .archived: return "trash"
        }
    }
}

enum KindleConnection: String {
    case offline = "Disconnected"
    case connecting = "Connecting…"
    case online = "Connected"
}

extension Studio {
    var kindleConnection: KindleConnection {
        if device != nil { return .online }
        if candidate != nil || (handlingDevice && sendingID == nil) { return .connecting }
        return .offline
    }

    var kindleStatusDescription: String {
        guard let device else { return "Kindle · " + L(kindleConnection.rawValue) }
        return [device.name, L(kindleConnection.rawValue), device.mode].joined(separator: " · ")
    }
}

struct KindleIndicator: View {
    let state: KindleConnection
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            switch state {
            case .online: Circle().fill(Color(rgb: scheme == .dark ? 0x52db99 : 0x087952))
            case .connecting: Circle().fill(Color(rgb: scheme == .dark ? 0xffc15d : 0xb45b08))
            case .offline: Circle().strokeBorder(.secondary, lineWidth: 1.3)
            }
        }.frame(width: 8, height: 8).accessibilityHidden(true)
    }
}

struct LibrarySidebar: View {
    @Environment(\.libraryStyle) private var look
    @EnvironmentObject private var studio: Studio
    let results: LibraryResults
    @State private var hovered: Shelf?

    private func header(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).tracking(1).textCase(.uppercase)
            .foregroundStyle(.secondary).padding(.leading, 11).padding(.vertical, 4)
    }

    private var kindleHeader: some View {
        Button {
            studio.desk = .kindle
        } label: {
            HStack(spacing: 6) {
                header("Kindle")
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }.padding(.trailing, 10).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .help(studio.kindleStatusDescription)
            .accessibilityLabel("Kindle")
            .accessibilityValue(studio.kindleStatusDescription)
    }

    private func link(_ shelf: Shelf) -> some View {
        let active = studio.shelf == shelf
        return Button {
            studio.shelf = shelf
        } label: {
            HStack(spacing: 9) {
                Image(systemName: shelf.symbol).frame(width: 18).foregroundStyle(
                    active ? Color.white : look.highlight)
                Text(L(shelf.rawValue)).font(.system(size: 13, weight: active ? .semibold : .medium))
                    .lineLimit(1).minimumScaleFactor(0.85)
                Spacer(minLength: 2)
                Text("\(results.counts[shelf, default:0])").font(.caption.weight(.medium).monospacedDigit())
                    .padding(.horizontal, 6).frame(minWidth: 22, minHeight: 19)
                    .background(active ? Color.white.opacity(0.19) : Color.primary.opacity(0.055), in: Capsule())
            }.foregroundStyle(active ? Color.white : .primary)
                .padding(.horizontal, 10).frame(height: 33)
                .background(
                    active ? look.accent : Color.primary.opacity(hovered == shelf ? 0.075 : 0),
                    in: RoundedRectangle(cornerRadius: min(look.radius, 10))
                )
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .onHover { inside in
                if inside { hovered = shelf } else if hovered == shelf { hovered = nil }
            }
            .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func selection(_ key: Category) -> Binding<String> {
        switch key {
        case .author: return $studio.writer
        case .series: return $studio.series
        case .genre: return $studio.genre
        case .tag: return $studio.tag
        case .format: return $studio.format
        }
    }

    @ViewBuilder private func category(_ key: Category) -> some View {
        let choice = selection(key)
        let values = results.categories[key, default: [:]]
        let open = studio.expandedCategories.contains(key)
        let selected = choice.wrappedValue
        Button {
            if open { studio.expandedCategories.remove(key) } else { studio.expandedCategories.insert(key) }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: open ? "chevron.down" : "chevron.right").font(.caption.bold()).frame(width: 18)
                Text(L(key.rawValue)).font(.system(size: 13, weight: .medium))
                if !selected.isEmpty { Circle().fill(look.accent).frame(width: 7, height: 7) }
                Spacer()
                Text("\(values.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }.padding(.leading, 10).padding(.trailing, 17).frame(height: 30).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(values.isEmpty && selected.isEmpty)
            .accessibilityValue(L(open ? "Expanded" : "Collapsed"))
        if open {
            let options = Set(values.keys).union(selected.isEmpty ? [] : [selected]).sorted {
                $0.localizedStandardCompare($1) == .orderedAscending
            }
            ForEach(options, id: \.self) { value in
                let active = selected == value
                Button {
                    choice.wrappedValue = active ? "" : value
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").font(.caption.bold()).opacity(active ? 1 : 0).frame(width: 18)
                        Text(key == .format ? value.uppercased() : value).lineLimit(1).help(value)
                        Spacer(minLength: 0)
                        Text("\(values[value, default:0])").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }.padding(.leading, 10).padding(.trailing, 17).frame(height: 28)
                        .background(look.accent.opacity(active ? 0.2 : 0), in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                header(L("Library"))
                link(.all)
                link(.reading)
                link(.favorites)
                link(.recent)
                link(.archived)
                Divider().padding(.vertical, 4)
                kindleHeader
                link(.delivered)
                link(.waiting)
                if studio.device != nil && studio.lastScan != .distantPast {
                    Text(L("Last scan") + " · " + studio.lastScan.formatted(date: .omitted, time: .shortened))
                        .font(.caption).foregroundStyle(.secondary).padding(.leading, 12).padding(.vertical, 3)
                }
                Divider().padding(.vertical, 4)
                header(L("Categories"))
                ForEach(Category.allCases, id: \.self) { category($0) }
            }.padding(9)
        }
        .frame(width: 210)
        .clipShape(RoundedRectangle(cornerRadius: look.radius))
        .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: look.radius))
        .overlay(RoundedRectangle(cornerRadius: look.radius).strokeBorder(.primary.opacity(0.07)))
    }
}
