import SwiftUI

struct SearchBox: View {
    @Environment(\.libraryStyle) private var look
    let title: String
    @Binding var text: String
    var busy = false
    var maxWidth: CGFloat = 340
    @FocusState private var active: Bool
    var body: some View {
        HStack(spacing: 9) {
            if busy {
                ProgressView().controlSize(.small).frame(width: 16)
            } else {
                Button {
                    active = true
                } label: {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                }.buttonStyle(.plain).keyboardShortcut("f").accessibilityLabel(title)
            }
            TextField(title, text: $text).textFieldStyle(.plain)
                .focused($active)
                .onExitCommand { if text.isEmpty { active = false } else { text = "" } }
            if text.isEmpty && !active {
                Text("⌘F").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    .padding(.horizontal, 5).padding(.vertical, 2).background(
                        .primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
            } else if !text.isEmpty {
                Button {
                    text = ""
                    active = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }.buttonStyle(.plain).accessibilityLabel(L("Clear search"))
            }
        }.font(.system(size: 14))
            .padding(.horizontal, 13).frame(minWidth: 188, idealWidth: 285, maxWidth: maxWidth).frame(height: 37)
            .background {
                StyleMaterial(shape: RoundedRectangle(cornerRadius: min(look.radius, 12), style: .circular))
            }
            .overlay(
                RoundedRectangle(cornerRadius: min(look.radius, 12), style: .circular).strokeBorder(
                    active ? look.accent : Color.primary.opacity(0.12), lineWidth: active ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: min(look.radius, 12), style: .circular)).onTapGesture {
                active = true
            }

    }
}

struct Pill: View {
    @Environment(\.libraryStyle) private var look
    let title: String
    let icon: String
    var prominent = false
    var body: some View {
        Label(title, systemImage: icon).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            .padding(.horizontal, 14).frame(height: 34)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background(prominent ? look.accent : Color.primary.opacity(0.08), in: look.controlShape)
            .contentShape(look.controlShape)
    }
}
