import SwiftUI

/// The art's focal point sits in the gap between navigation and the import menu.
struct PanoramaLayout {
    static let height: CGFloat = 203
    let width: CGFloat
    private var compact: CGFloat { min(1, max(0, (1160 - width) / 220)) }
    var tabPadding: CGFloat { 12 - compact * 4 }
    var tabOffset: CGFloat { -compact * 48 }
    var focalFraction: CGFloat { 0.746 - compact * 0.032 }
}

/// Coordinates in the artwork's 100-unit canvas, before tilting the equator.
struct OrbitLayout {
    static let tilt = Angle.degrees(-17)
    static let opening: CGFloat = 0.24
    static let moon = CGPoint(x: -39, y: -21)
    static let radius: CGFloat = 28
    // Cut the upper hemisphere out of the ring plane. Only the near
    // half of each annulus may cross the face of the planet.
    static let ringMask: Path = {
        var mask = Path(CGRect(x: -64, y: -32, width: 128, height: 64))
        mask.move(to: CGPoint(x: -radius, y: 0))
        mask.addArc(center: .zero, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        mask.closeSubpath()
        return mask
    }()

    let center: CGPoint
    let scale: CGFloat

    init(width: CGFloat, focus: CGFloat) {
        let compact = width <= 220
        // Keep the right tip clear of the selected style's checkmark.
        let x = width * (compact ? 0.46 : focus)
        if compact {
            scale = min(1, width / 172)
        } else {
            let room = width - x - 214 * 100 / PanoramaLayout.height
            scale = min(1, max(0.44, min((width - 340) / 305, room / 58)))
        }
        center = CGPoint(x: x, y: 40 + (1 - scale) * 30)
    }

    // Leave space around the satellite and both edges of the rings.
    func obscuresStar(x: CGFloat, y: CGFloat) -> Bool {
        let dx = (x - center.x) / scale
        guard abs(dx) < 66 else { return false }
        let dy = (y - center.y) / scale
        if hypot(dx - Self.moon.x, dy - Self.moon.y) < 10 || hypot(dx, dy) < 31 { return true }
        let c = cos(Self.tilt.radians)
        let s = sin(Self.tilt.radians)
        return hypot(dx * c + dy * s, (dy * c - dx * s) / (Self.opening + 0.055)) < 65
    }
}

struct StyleArtwork: View {
    let style: LibraryStyle
    var thumbnail = false
    var time: TimeInterval = 0
    var body: some View {
        Canvas { context, size in
            guard size.height > 0 else { return }
            // Coordinates are measured in hundredths of the illustration height.
            let unit = size.height / 100
            context.scaleBy(x: unit, y: unit)
            let focus = size.width < 500 ? 0.62 : PanoramaLayout(width: size.width).focalFraction
            var art = Illustration(g: context, w: size.width / unit, time: time, focus: focus)
            art.paint(style, thumbnail: thumbnail)
        }.accessibilityHidden(true)
    }
}

/// Keep the animated layer separate from the library so reading and selection
/// state never participate in frame updates or artwork transitions.
struct Panorama: View {
    @Environment(\.libraryStyle) private var look
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let dark = scheme == .dark
        let paper = look.paper
        let wash = !dark && look == .ink
        ZStack(alignment: .top) {
            paper
            let nuit = look == .nuit
            Scenery(panoramic: true, animate: phase == .active && !reduced && !previewMode)
                .frame(height: nuit ? NuitLayout.height : PanoramaLayout.height)
                .mask(
                    LinearGradient(
                        stops: nuit ? NuitLayout.fade : [
                            .init(color: .white, location: 0),
                            .init(color: .white, location: 0.53),
                            .init(color: .white.opacity(dark ? 0.43 : 0.28), location: 0.75),
                            .init(color: .clear, location: 1),
                        ], startPoint: .top, endPoint: .bottom))
                .padding(.top, nuit ? 19 : 0)
            if !nuit {
                LinearGradient(
                    stops: [
                        .init(color: paper.opacity(wash ? 0.82 : 0.45), location: 0),
                        .init(color: paper.opacity(wash ? 0.72 : 0.42), location: 0.35),
                        .init(color: .clear, location: 0.68),
                        .init(color: .clear, location: 0.78),
                        .init(color: paper.opacity(wash ? 0.91 : 0.70), location: 1),
                    ], startPoint: .leading, endPoint: .trailing)
            }
        }.animation(reduced ? nil : StyleMotion.background, value: look)
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct Scenery: View {
    var panoramic = false
    var animate = false
    @Environment(\.libraryStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        ZStack {
            AnimatedArtwork(style: style, thumbnail: panoramic, playing: animate)
                .id(style)
                .transition(
                    reduced
                        ? .identity
                        : .asymmetric(
                            insertion: .modifier(
                                active: SceneReveal(style: style, progress: 0),
                                identity: SceneReveal(style: style, progress: 1)),
                            removal: .opacity.animation(.linear(duration: 0.1).delay(StyleMotion.duration - 0.1))))
        }.animation(reduced ? nil : StyleMotion.background, value: style)
    }
}

// Keep the clock local to one scene. Pausing the window preserves the
// positions on screen and resuming it never catches up with wall time.
struct ArtworkClock {
    private var elapsed: TimeInterval = 0
    private var started: Date?

    func time(at date: Date) -> TimeInterval {
        elapsed + (started.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    mutating func setPlaying(_ playing: Bool, at date: Date) {
        elapsed = time(at: date)
        started = playing ? date : nil
    }
}

extension LibraryStyle {
    var hasLightOverlay: Bool { self == .pines || self == .arcade || self == .nuit }
}

struct AnimatedArtwork: View {
    let style: LibraryStyle
    let thumbnail: Bool
    let playing: Bool
    @State private var clock = ArtworkClock()
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let active = playing && !reduced && !previewMode
        let lightsOnly = style.hasLightOverlay
        ZStack {
            // The city and hundreds of trees are static. Only update their lights.
            if lightsOnly { StyleArtwork(style: style, thumbnail: thumbnail) }
            TimelineView(.animation(minimumInterval: 1.0 / 15, paused: !active)) { frame in
                let t = reduced ? 0 : clock.time(at: frame.date)
                if lightsOnly {
                    SceneryLights(style: style, time: t)
                } else {
                    StyleArtwork(style: style, thumbnail: thumbnail, time: t)
                }
            }
        }
        .onChange(of: active, initial: true) { clock.setPlaying(active, at: .now) }
    }
}

struct SceneryLights: View {
    let style: LibraryStyle
    let time: TimeInterval

    var body: some View {
        Canvas { g, size in
            guard size.height > 0 else { return }
            let unit = size.height / 100
            g.scaleBy(x: unit, y: unit)
            let w = size.width / unit
            let focus = size.width < 500 ? 0.62 : PanoramaLayout(width: size.width).focalFraction
            let art = Illustration(g: g, w: w, time: time, focus: focus)
            switch style {
            case .arcade: art.cityLights()
            case .pines: art.fireflies()
            case .nuit: art.nuitLights()
            default: break
            }
        }.accessibilityHidden(true)
    }
}

// Mask just the illustration. Books, focus and scroll position stay in place.
private struct SceneReveal: AnimatableModifier {
    let style: LibraryStyle
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func body(content: Content) -> some View {
        content.mask {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                var path = Path()
                if progress >= 1 {
                    path.addRect(CGRect(origin: .zero, size: size))
                } else if style == .orbit || style == .harvest || style == .nuit {
                    let r = hypot(w, h) * progress
                    path.addEllipse(in: CGRect(x: 0.8 * w - r, y: 0.45 * h - r, width: 2 * r, height: 2 * r))
                } else if style == .arcade {
                    for row in 0..<8 {
                        let shift = CGFloat((row * 13) % 8) / 8
                        let width = w * max(0, min(1, progress * 1.4 - shift * 0.4))
                        path.addRect(CGRect(x: w - width, y: h * CGFloat(row) / 8, width: width, height: h / 8 + 1))
                    }
                } else {
                    path.move(to: .init(x: 0, y: h))
                    for i in 0...100 {
                        let t = CGFloat(i) / 100
                        let offset = style == .ink ? 0.5 - t : 0.26 * sin(t * 16 + progress * 6)
                        path.addLine(to: .init(x: t * w, y: h * (1.5 - 2 * progress + offset)))
                    }
                    path.addLine(to: .init(x: w, y: h))
                    path.closeSubpath()
                }
                context.fill(path, with: .color(.white))
            }
        }
    }
}

private struct Illustration {
    var g: GraphicsContext
    let w: CGFloat
    let time: TimeInterval
    var bounds: Path { Path(CGRect(x: 0, y: 0, width: w, height: 100)) }
    let focus: CGFloat
    var x: CGFloat { w * focus }

    func sky(_ colors: [Int]) {
        g.fill(
            bounds,
            with: .linearGradient(
                Gradient(colors: colors.map { Color(rgb: $0) }), startPoint: .zero, endPoint: CGPoint(x: 0, y: 100)))
    }
    func dot(_ a: CGFloat, _ b: CGFloat, _ r: CGFloat, _ c: Int, _ alpha: Double = 1) {
        g.fill(
            Path(ellipseIn: CGRect(x: a - r, y: b - r, width: r * 2, height: r * 2)),
            with: .color(Color(rgb: c).opacity(alpha)))
    }
    func rect(_ a: CGFloat, _ b: CGFloat, _ width: CGFloat, _ height: CGFloat, _ c: Int) {
        g.fill(Path(CGRect(x: a, y: b, width: width, height: height)), with: .color(Color(rgb: c)))
    }
    func polygon(_ points: [CGPoint], _ color: Int) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        g.fill(path, with: .color(Color(rgb: color)))
    }
    func landscape(_ color: Int, step: CGFloat = 1, _ height: (CGFloat) -> CGFloat) {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 100))
        for i in stride(from: CGFloat.zero, through: w + step, by: step) {
            let y = height(i)
            p.addLine(to: CGPoint(x: i, y: y))
            if step > 1 { p.addLine(to: CGPoint(x: i + step, y: y)) }
        }
        p.addLine(to: CGPoint(x: w + step, y: 102))
        p.closeSubpath()
        g.fill(p, with: .color(Color(rgb: color)))
    }
    func stars(_ density: Int, behind layout: OrbitLayout? = nil) {
        for i in 0..<density {
            let a = CGFloat((i * i * 31 + 17 * i + 9) % 1021) / 1021 * w
            let b = CGFloat((i * 71 + 37) % 127) * 0.68
            if layout?.obscuresStar(x: a, y: b) == true { continue }
            let glow = i.isMultiple(of: 3) ? 0.6 + 0.32 * sin(time * 1.1 + Double(i)) : 0.67
            dot(a, b, 0.25 + CGFloat(i % 4) * 0.11, 0xffffff, glow)
            if i % 17 == 0 {
                rect(a - 1.6, b - 0.18, 3.2, 0.36, 0xffffff)
                rect(a - 0.18, b - 1.6, 0.36, 3.2, 0xffffff)
            }
        }
    }

    func cityLights() {
        // Only the unlit windows change. Keep the two-pixel grid of the skyline.
        for i in 0...Int(w / 18) {
            let a = CGFloat(i * 18 + 2 + i % 3 * 4)
            let b = CGFloat(63 + (i * 23) % 28)
            let glow = max(0, sin(time * 0.85 + Double(i) * 2.4))
            g.fill(
                Path(CGRect(x: a, y: b, width: 2, height: 4)),
                with: .color(Color(rgb: 0xffce81).opacity(glow * glow)))
        }
        let progress = time.truncatingRemainder(dividingBy: 11) / 2.2
        guard progress < 1 else { return }
        let head = x + 44 - 87 * progress
        for i in 0..<10 {
            let a = floor(head / 2) * 2 + CGFloat(i * 2)
            let b = floor((10 + (x - a) * 0.27) / 2) * 2
            let alpha = sin(progress * .pi) * (1 - Double(i) / 10)
            g.fill(
                Path(CGRect(x: a, y: b, width: 2, height: 2)),
                with: .color(Color(rgb: i == 0 ? 0xfffbe0 : 0xffc7ba).opacity(alpha)))
        }
    }

    func fireflies() {
        for i in 0..<Int(w / 19) {
            let seed = Double(i) * 2.39
            let a = CGFloat(i) * 19 + 8 * sin(seed + time * 0.52)
            let b = CGFloat(41 + (i * 37) % 31) + 6 * cos(seed + time * 0.83)
            let pulse = 0.5 + 0.5 * sin(seed + time * 1.35)
            let glow = pulse * pulse
            dot(a, b, 3.4, 0xdfff94, glow * 0.12)
            dot(a, b, 1.7, 0xdfff94, glow * 0.29)
            dot(a, b, 0.85, 0xfff7a4, glow)
        }
    }

    private func orbit(_ layout: OrbitLayout) {
        var scene = g
        scene.translateBy(x: layout.center.x, y: layout.center.y)
        scene.scaleBy(x: layout.scale, y: layout.scale)
        let moon = OrbitLayout.moon
        scene.fill(
            Path(ellipseIn: CGRect(x: moon.x - 12, y: moon.y - 12, width: 24, height: 24)),
            with: .radialGradient(
                Gradient(colors: [Color(rgb: 0x7bcfff).opacity(0.3), .clear]),
                center: moon, startRadius: 3, endRadius: 12))
        let satellite = Path(ellipseIn: CGRect(x: moon.x - 5.7, y: moon.y - 5.7, width: 11.4, height: 11.4))
        scene.fill(
            satellite,
            with: .radialGradient(
                Gradient(colors: [
                    Color(rgb: 0xf3ffff), Color(rgb: 0x9de4ff), Color(rgb: 0x5296d6),
                    Color(rgb: 0x33569b), Color(rgb: 0x202952),
                ]), center: CGPoint(x: moon.x + 3.8, y: moon.y - 4.1), startRadius: 0, endRadius: 11.5))
        scene.stroke(satellite, with: .color(Color(rgb: 0xb5eaff).opacity(0.35)), lineWidth: 0.24)

        // The cloud latitudes and rings share one tilted equator.
        scene.rotate(by: OrbitLayout.tilt)
        let r = OrbitLayout.radius
        let planet = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        let light = CGPoint(x: 21, y: -17)
        scene.fill(
            Path(ellipseIn: CGRect(x: -38, y: -38, width: 76, height: 76)),
            with: .radialGradient(
                Gradient(colors: [Color(rgb: 0xf790b8).opacity(0.18), .clear]),
                center: .zero, startRadius: 25, endRadius: 38))
        scene.fill(
            planet,
            with: .radialGradient(
                Gradient(colors: [
                    Color(rgb: 0xffecd0), Color(rgb: 0xf29685), Color(rgb: 0x984d89), Color(rgb: 0x352969),
                    Color(rgb: 0x151632),
                ]), center: light, startRadius: 0, endRadius: 56))

        let opening = OrbitLayout.opening
        var surface = scene
        surface.clip(to: planet)
        for i in -4...4 {
            let latitude = CGFloat(i) * 5.6
            let radius = sqrt(r * r - latitude * latitude)
            var band = Path()
            // Stop the projected parallel where it meets the visible limb.
            let cosTilt = sqrt(1 - opening * opening)
            let horizon = acos(latitude * opening / (radius * cosTilt))
            for j in -24...24 {
                let angle = CGFloat(j) * horizon / 24
                let wave = 0.85 * sin(3 * angle + time * 0.28 + CGFloat(i))
                let y = latitude * cosTilt + opening * radius * cos(angle) + wave * cos(CGFloat(j) * .pi / 48)
                let point = CGPoint(x: radius * sin(angle), y: y)
                if j == -24 { band.move(to: point) } else { band.addLine(to: point) }
            }
            surface.stroke(
                band, with: .color(.white.opacity(i.isMultiple(of: 2) ? 0.045 : 0.075)),
                style: StrokeStyle(lineWidth: i.isMultiple(of: 3) ? 2.5 : 1.15, lineCap: .round))
        }
        surface.stroke(
            planet,
            with: .radialGradient(
                Gradient(colors: [.white.opacity(0.6), .clear]), center: light, startRadius: 0, endRadius: 35),
            lineWidth: 1.5)

        // A faint shadow falls only on the planet below the near rim.
        surface.clip(to: Path(CGRect(x: -r, y: 0, width: 2 * r, height: r)))
        surface.stroke(
            Path(ellipseIn: CGRect(x: -49, y: 3 - 49 * opening, width: 98, height: 98 * opening)),
            with: .color(Color(rgb: 0x160f39).opacity(0.32)), lineWidth: 3.3)

        scene.clip(to: OrbitLayout.ringMask, style: FillStyle(eoFill: true))
        scene.scaleBy(x: 1, y: opening)
        let lightBands = Gradient(colors: [
            Color(rgb: 0xa697d2), Color(rgb: 0xe7bdd2), Color(rgb: 0xffdab4),
            Color(rgb: 0xffedcd), Color(rgb: 0xffc48e),
        ])
        let shine = GraphicsContext.Shading.linearGradient(
            lightBands, startPoint: CGPoint(x: -60, y: 0), endPoint: CGPoint(x: 60, y: 0))
        for (radius, width, opacity) in [
            (38.0, 3.5, 0.22), (41.4, 2.6, 0.48), (46.6, 7.2, 0.94),
            (51.1, 1.1, 0.82), (55.9, 4.8, 0.68), (59.6, 1.0, 0.82),
        ] {
            scene.opacity = opacity
            scene.stroke(
                Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)),
                with: shine, lineWidth: width)
        }
    }

    mutating func paint(_ style: LibraryStyle, thumbnail: Bool) {
        let shade: Int
        switch style {
        case .nuit:
            shade = 0x070e21
            nuit()
        case .orbit:
            shade = 0x060c23
            sky([0x060c23, 0x24316c, 0x407aa1])
            let layout = OrbitLayout(width: w, focus: focus)
            stars(Int(w * 0.55), behind: layout)
            orbit(layout)
            landscape(0x10182e) { a in 107 - 20 * cos((a - self.x) * 0.012 + 1) }
        case .ink:
            shade = 0x171719
            sky([0xfffaf0, 0xebe4d9])
            for i in 0..<88 {
                let t = CGFloat(i) * (.pi / 44)
                let d = 35 + CGFloat((i * 17) % 47)
                polygon(
                    [
                        CGPoint(x: x + cos(t) * d, y: 51 + sin(t) * d),
                        CGPoint(x: x + cos(t - 0.012) * w * 2, y: 51 + sin(t - 0.012) * w * 2),
                        CGPoint(x: x + cos(t + 0.013) * w * 2, y: 51 + sin(t + 0.013) * w * 2),
                    ], 0x262428)
            }
            dot(x, 47, w > 220 && w < 505 ? 26 : 33, 0xdf3629)
            for i in 0..<Int(w / 9) + 1 {
                let a = CGFloat(i * 9)
                let b = CGFloat(60 + (i * 37 + i * i * 3) % 25)
                rect(a, b, 9, 100 - b, 0x18181a)
                rect(a + 2, b - 3, 4, 4, 0x18181a)
                if i % 3 == 0 { rect(a + 3, b - 10, 0.7, 11, 0x18181a) }
                for j in 0..<4 where (i + j) % 3 != 0 { rect(a + 2, b + 4 + CGFloat(j * 6), 3, 2, 0xfff9ec) }
            }
            for i in 0..<4 {
                let phase = time * 2.6 + Double(i) * 1.7
                let a = x - 30 + CGFloat(i * 16) + 5 * sin(time * 0.45 + Double(i) * 0.3)
                let b = CGFloat(29 + (i * 19) % 23) + 1.6 * sin(phase * 0.5)
                let lift = 2.6 + 2.1 * sin(phase)
                polygon(
                    [
                        .init(x: a - 7, y: b - lift), .init(x: a, y: b), .init(x: a + 6, y: b - lift - 1),
                        .init(x: a, y: b + 3),
                    ], 0x151515)
            }
        case .harvest:
            shade = 0x4d251f
            sky([0xec7b49, 0xffcb70, 0xffefd0])
            dot(x, 46, 34, 0xffd782, 0.46)
            dot(x, 46, 26, 0xfff3c9)
            landscape(0xd76940) { a in 57 + sin(a * 0.04) * 8 + cos(a * 0.019) * 4 }
            landscape(0xe99833) { a in 69 + cos(a * 0.049) * 9 }
            landscape(0x9e4529) { a in 79 + sin((a - self.x) * 0.044) * 9 }
            for i in 0..<9 {
                let a = x - 69 + CGFloat(i * 6) + CGFloat(i % 3) * 2
                let h = CGFloat(16 + (i * 13) % 26)
                let b = 81 + sin((a - x) * 0.044) * 9
                var tree = g
                tree.translateBy(x: a + h / 10, y: b)
                tree.rotate(by: .degrees(3.2 * sin(time * 1.45 - Double(i) * 0.42)))
                tree.fill(
                    Path(ellipseIn: CGRect(x: -h / 10, y: -h, width: h / 5, height: h + 4)),
                    with: .color(Color(rgb: 0x562b27)))
            }
            landscape(0x562b27) { a in 96 + cos((a - self.x) * 0.04) * 11 }
        case .arcade:
            shade = 0x210d37
            sky([0x39155d, 0xda4568, 0xffad6a])
            stars(Int(w * 0.22))
            for i in -12...12 where i < 3 || i % 3 != 0 {
                let r = floor(sqrt(CGFloat(156 - i * i))) * 2
                rect(x - r, 45 + CGFloat(i * 2), 2 * r, 2, 0xffdf8d)
            }
            landscape(0x873675, step: 3) { a in 59 + 12 * sin(a * 0.062) + 5 * cos(a * 0.12) }
            landscape(0x4f245f, step: 3) { a in 70 + 9 * sin(a * 0.073) + 6 * cos(a * 0.16) }
            for i in 0..<Int(w / 18) + 1 {
                let a = CGFloat(i * 18)
                let b = CGFloat(59 + (i * 23) % 28)
                rect(a, b, 16, 100 - b, 0x241739)
                for j in 0...3 { rect(a + CGFloat(j * 2), b - CGFloat(j * 2), 16 - CGFloat(j * 4), 2, 0x241739) }
                for j in 0...2 where i % 3 != j { rect(a + 2 + CGFloat(j * 4), b + 4, 2, 4, 0xffbd63) }
            }
            rect(0, 93, w, 7, 0x201232)
        case .tide:
            shade = 0x082b44
            sky([0x87c9d4, 0xfff2d6, 0xdddcc8])
            dot(x, 37, 22, 0xe56448)
            polygon([.init(x: x - 100, y: 76), .init(x: x - 42, y: 32), .init(x: x + 23, y: 76)], 0x597c92)
            polygon(
                [
                    .init(x: x - 60, y: 46), .init(x: x - 42, y: 32), .init(x: x - 23, y: 45), .init(x: x - 37, y: 41),
                    .init(x: x - 39, y: 45), .init(x: x - 44, y: 39),
                ], 0xffefcf)
            for layer in 0..<4 {
                let phase = time * (0.15 + Double(layer) * 0.035)
                let offset = CGFloat(layer) * 12
                landscape([0x367f99, 0x15587c, 0x0b4168, 0x092e50][layer]) { a in
                    64 + offset + 9 * sin(a / 19 + offset / 3 + phase)
                }
                for j in 0..<3 {
                    var path = Path()
                    for i in 0...Int(w + 1) {
                        let a = CGFloat(i)
                        let y = 64 + offset + CGFloat(j) * 3 + 9 * sin(a / 19 + offset / 3 + phase)
                        let p = CGPoint(x: a, y: y)
                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    g.stroke(
                        path, with: .color(Color(rgb: 0xfff0ce).opacity(j == 0 ? 0.94 : 0.44)),
                        lineWidth: j == 0 ? 1.5 : 0.5)
                }
            }
        case .pines:
            shade = 0x081d1e
            sky([0x12464c, 0x86bd9e, 0xffe2b0])
            dot(x, 32, 17, 0xffecc2)
            for layer in 0...3 {
                let color = [0x48837b, 0x22615b, 0x113d38, 0x072524][layer]
                let h = CGFloat(42 + layer * 16)
                let phase = CGFloat(layer) * 1.6
                landscape(color) { a in h + 12 * sin(a / 38 + phase) }
                if layer == 0 { continue }
                let strideWidth = 3 + layer * 3
                for i in 0...Int(w / CGFloat(strideWidth)) + 1 {
                    let a = CGFloat(i * strideWidth)
                    let b = h + 12 * sin(a / 38 + phase) + 5
                    let height = CGFloat(layer * (9 + (i * 37) % 11))
                    for j in 0...2 {
                        let start = b - height + height * CGFloat(j) * 0.22
                        let r = height * CGFloat(j + 4) / 30
                        polygon(
                            [
                                .init(x: a, y: start), .init(x: a - r, y: start + height * 0.57),
                                .init(x: a + r, y: start + height * 0.57),
                            ], color)
                    }
                }
            }
        }
        if !thumbnail {
            g.fill(
                bounds,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(rgb: shade).opacity(0.98), location: 0),
                        .init(color: Color(rgb: shade).opacity(0.85), location: min(0.77, 415 / max(1, w * 0.79))),
                        .init(color: .clear, location: 1),
                    ]), startPoint: .zero, endPoint: CGPoint(x: w * 0.79, y: 0)))
        }
    }
}

// The moon and Nuit stay at their native aspect ratio. Only the empty
// sky between them changes width as the window is resized.
struct NuitLayout {
    static let height: CGFloat = 230
    // The crescent ends 43 units into the fixed left slice. Leave room for its glow.
    static let logoOffset = height * 0.36
    static let fade: [Gradient.Stop] = [
        .init(color: .clear, location: 0),
        .init(color: .white.opacity(0.24), location: 0.10),
        .init(color: .white, location: 0.29),
        .init(color: .white, location: 0.68),
        .init(color: .clear, location: 1),
    ]
    static let sky: NSImage? = {
        let url = Bundle.main.url(forResource: "nuit-sky", withExtension: "png")
            ?? URL(fileURLWithPath: "Art/Nuit.png")
        return NSImage(contentsOf: url)
    }()

    // Widths are in hundredths of the canvas height. Narrow previews crop
    // the middle of the painting before cropping either subject.
    let width: CGFloat
    var edge: CGFloat { min(93, width * 0.47) }
    var middle: CGFloat { width - 2 * edge }
}

extension Illustration {
    fileprivate func nuit() {
        guard let sky = NuitLayout.sky, w > 0 else { return }
        let layout = NuitLayout(width: w)
        let image = g.resolve(Image(nsImage: sky))
        func slice(_ left: CGFloat, _ width: CGFloat, _ origin: CGFloat, _ scale: CGFloat) {
            var layer = g
            layer.clip(to: Path(CGRect(x: left, y: 0, width: width, height: 100)))
            layer.draw(image, in: CGRect(x: origin, y: 0, width: 300 * scale, height: 100))
        }
        let stretch = layout.middle / (300 - 2 * layout.edge)
        slice(0, layout.edge, 0, 1)
        slice(layout.edge, layout.middle, layout.edge * (1 - stretch), stretch)
        slice(w - layout.edge, layout.edge, w - 300, 1)
    }

    fileprivate func nuitLights() {
        let layout = NuitLayout(width: w)
        for i in 0..<Int(w / 13) {
            let a = layout.edge + CGFloat((i * 73 + 11) % 127) / 127 * layout.middle
            let b = CGFloat((i * 29 + 12) % 64) + 10
            let light = 0.5 + 0.5 * sin(0.95 * time + Double(i) * 2.7)
            dot(a, b, 1.1, 0xffcb74, 0.10 * light)
            dot(a, b, 0.35, 0xffedb5, 0.75 * light)
        }
    }
}
