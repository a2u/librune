import SwiftUI

enum LibraryStyle: String, CaseIterable {
    case pines, orbit, ink, harvest, arcade, tide, nuit

    var title: String {
        switch self {
        case .orbit: return L("Orbit")
        case .ink: return L("Ink")
        case .harvest: return L("Harvest")
        case .arcade: return L("Arcade")
        case .tide: return L("Tide")
        case .pines: return L("Pines")
        case .nuit: return L("Nuit’s Sky")
        }
    }
    var scheme: ColorScheme {
        switch self {
        case .orbit, .arcade, .pines, .nuit: return .dark
        case .ink, .harvest, .tide: return .light
        }
    }
    var typeface: Font.Design {
        switch self {
        case .ink, .orbit: return .default
        case .arcade: return .monospaced
        case .pines: return .rounded
        default: return .serif
        }
    }
    var accent: Color {
        switch self {
        case .orbit: return Color(rgb: 0x106999)
        case .ink: return Color(rgb: 0x202023)
        case .harvest: return Color(rgb: 0xa04424)
        case .arcade: return Color(rgb: 0xae285c)
        case .tide: return Color(rgb: 0x145e78)
        case .pines: return Color(rgb: 0x217458)
        case .nuit: return Color(rgb: 0x354e99)
        }
    }
    var highlight: Color {
        switch self {
        case .orbit: return Color(rgb: 0x82e0ff)
        case .arcade: return Color(rgb: 0xff9fca)
        case .pines: return Color(rgb: 0x99e2be)
        case .nuit: return Color(rgb: 0xebc780)
        case .ink: return Color(rgb: 0xc43228)
        default: return accent
        }
    }
    var paper: Color {
        switch self {
        case .orbit: return Color(rgb: 0x070d1d)
        case .ink: return Color(rgb: 0xf8f8f4)
        case .harvest: return Color(rgb: 0xfff3db)
        case .arcade: return Color(rgb: 0x1d102f)
        case .tide: return Color(rgb: 0xe9f3f5)
        case .pines: return Color(rgb: 0x0d211d)
        case .nuit: return Color(rgb: 0x070e21)
        }
    }
    var radius: CGFloat {
        switch self {
        case .ink: return 3
        case .arcade: return 6
        case .harvest: return 14
        case .nuit: return 10
        default: return 18
        }
    }
    var controlShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: self == .ink || self == .arcade ? radius : 32, style: .circular)
    }
}

extension Color {
    init(rgb value: Int) {
        self.init(
            red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255
        )
    }
}

private struct StyleKey: EnvironmentKey {
    static let defaultValue = LibraryStyle.pines
}
extension EnvironmentValues {
    var libraryStyle: LibraryStyle {
        get { self[StyleKey.self] }
        set { self[StyleKey.self] = newValue }
    }
}

// Keep the background and artwork on the same timeline. The steeper curve
// shortens the interval when text and paper have similar brightness.
enum StyleMotion {
    static let duration = 0.45
    static let background = Animation.easeInOut(duration: duration)
    static let controls = Animation.timingCurve(0.85, 0, 0.15, 1, duration: duration)
}

struct LibraryAppearance: ViewModifier {
    let style: LibraryStyle
    @Environment(\.accessibilityReduceMotion) private var reduced

    func body(content: Content) -> some View {
        content
            .environment(\.libraryStyle, style)
            .environment(\.colorScheme, style.scheme)
            .tint(style.accent)
            .animation(reduced ? nil : StyleMotion.controls, value: style)
            .preferredColorScheme(style.scheme)
    }
}

// AppKit switches materials immediately. Crossfade only the backing layers
// so the controls keep their focus and selection.
struct StyleMaterial<Outline: Shape>: View {
    @Environment(\.colorScheme) private var scheme
    let shape: Outline

    var body: some View {
        ZStack {
            shape.fill(.regularMaterial)
                .environment(\.colorScheme, scheme)
                .id(scheme)
                .transition(.opacity)
        }
    }
}

// Playback is a preview. Only an explicit choice updates the saved preference.
@MainActor final class AppearanceModel: ObservableObject {
    static let key = "papyroVisualStyle"
    private let defaults: UserDefaults
    @Published private(set) var chosen: LibraryStyle
    @Published private(set) var preview: LibraryStyle?
    @Published private(set) var isOpen = false
    @Published private(set) var playing = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        chosen = LibraryStyle(rawValue: defaults.string(forKey: Self.key) ?? "") ?? .pines
    }
    var visible: LibraryStyle { preview ?? chosen }
    func toggle() {
        if isOpen { close() } else { isOpen = true }
    }
    func close() {
        playing = false
        preview = nil
        isOpen = false
    }
    func choose(_ style: LibraryStyle) {
        playing = false
        chosen = style
        preview = nil
        defaults.set(style.rawValue, forKey: Self.key)
    }
    func togglePlayback() {
        guard isOpen else { return }
        playing.toggle()
        if playing && preview == nil { advance() }
    }
    func advance() {
        guard playing && isOpen else { return }
        let styles = LibraryStyle.allCases
        let current = styles.firstIndex(of: visible) ?? 0
        preview = styles[(current + 1) % styles.count]
    }
}

struct StyleDock: View {
    @ObservedObject var model: AppearanceModel
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var hovered: LibraryStyle?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "paintpalette.fill").foregroundStyle(model.visible.highlight)
                Text(L("Visual style")).font(.headline)
                Text("·").foregroundStyle(.secondary)
                Text(model.visible.title).fontWeight(.medium)
                Spacer()
                if model.preview != nil {
                    Button(L("Use this style")) { model.choose(model.visible) }
                        .buttonStyle(.borderedProminent)
                }
                Button {
                    model.togglePlayback()
                } label: {
                    Image(systemName: model.playing ? "pause.fill" : "play.fill")
                        .frame(width: 28, height: 26).background(.primary.opacity(0.08), in: Capsule())
                }.buttonStyle(.plain)
                    .help(L(model.playing ? "Pause" : "Preview styles"))
                    .accessibilityLabel(L(model.playing ? "Pause" : "Preview styles"))
                Button {
                    model.close()
                } label: {
                    Image(systemName: "xmark").font(.body.bold()).frame(width: 28, height: 26)
                        .background(.primary.opacity(0.08), in: Capsule())
                }.buttonStyle(.plain).help(L("Close")).accessibilityLabel(L("Close")).keyboardShortcut(.cancelAction)
            }
            HStack(spacing: 10) {
                ForEach(LibraryStyle.allCases, id: \.self) { style in
                    let current = model.visible == style
                    Button {
                        model.choose(style)
                    } label: {
                        VStack(spacing: 6) {
                            AnimatedArtwork(style: style, thumbnail: true, playing: hovered == style && phase == .active)
                                .frame(width: 92, height: 48).clipShape(RoundedRectangle(cornerRadius: 9))
                                .overlay(alignment: .topTrailing) {
                                    if model.chosen == style {
                                        Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette)
                                            .foregroundStyle(.white, .black.opacity(0.8)).font(.title3).padding(4)
                                    }
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12).inset(by: -3)
                                        .strokeBorder(
                                            Color.primary.opacity(current ? 0.9 : hovered == style ? 0.5 : 0.0),
                                            lineWidth: 2))
                            Text(style.title).font(.system(size: 12, weight: current ? .bold : .medium))
                                .lineLimit(1).minimumScaleFactor(0.80).frame(width: 92)
                                .foregroundStyle(current ? Color.primary : .secondary)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(style.title)
                        .accessibilityAddTraits(model.chosen == style ? .isSelected : [])
                        .onHover { inside in
                            if inside { hovered = style } else if hovered == style { hovered = nil }
                        }
                }
            }
        }.padding(.horizontal, 18).padding(.vertical, 10)
            .frame(width: 744).background { StyleMaterial(shape: RoundedRectangle(cornerRadius: 22)) }
            .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
            .task(id: model.playing && phase == .active) {
                guard model.playing, phase == .active else { return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(5)) } catch { return }
                    model.advance()
                }
            }
            .onChange(of: reduced) { if reduced && model.playing { model.togglePlayback() } }
    }
}
