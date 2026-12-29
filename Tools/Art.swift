import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255,
        alpha: 1)
}
func draw(_ w: Int, _ h: Int, _ name: String, _ paint: () -> Void) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!
    paint()
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name))
}
if !CommandLine.arguments.contains("--samples") {
    let mark = NSImage(contentsOfFile: "Art/Mark.svg")!
    let name = NSImage(contentsOfFile: "Art/Librune.svg")!
    draw(1024, 1024, ".build/icon.png") {
        let tile = NSBezierPath(roundedRect: NSRect(x: 86, y: 86, width: 852, height: 852), xRadius: 196, yRadius: 196)
        NSGradient(colors: [color(0x101139), color(0x312779), color(0x7955f1)])!.draw(in: tile, angle: 120)
        color(0x9176fa).withAlphaComponent(0.55).setStroke()
        tile.lineWidth = 5
        tile.stroke()
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = .init(width: 0, height: -20)
        shadow.shadowBlurRadius = 30
        shadow.shadowColor = color(0x110b2b).withAlphaComponent(0.5)
        shadow.set()
        mark.draw(in: NSRect(x: 178, y: 156, width: 674, height: 674))
        NSGraphicsContext.restoreGraphicsState()
    }
    draw(1024, 1024, ".build/Mark.png") { mark.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024)) }
    draw(1024, 320, ".build/Librune.png") { name.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 320)) }
}
if CommandLine.arguments.contains("--samples") {
    let titles = [
        "The Quiet Orbit", "Atlas of Tides", "Semaphore", "Glass Cities", "Notes on Moss", "The Other Season",
        "Small Hours", "The Fold", "Pollen", "Rivermouth", "Час світла", "Алые облака",
    ]
    let authors = [
        "Ada Kestrel", "Noel Carver", "Lou Delmar", "Dara Pike", "Vera Rowan", "May Shore", "Lina Vale", "Evan Reed",
        "Flor Kent", "Rue Allen", "Лія Степ", "Анна Река",
    ]
    for i in titles.indices {
        let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
            ".build/sample-work")
        let fm = FileManager.default
        try! fm.createDirectory(at: dir.appendingPathComponent("META-INF"), withIntermediateDirectories: true)
        func write(_ name: String, _ text: String) { try! Data(text.utf8).write(to: dir.appendingPathComponent(name)) }
        let name = titles[i]
        let author = authors[i]
        draw(480, 720, dir.appendingPathComponent("art.png").path) {
            let bg = [
                0x18263d, 0x275f74, 0xcf5037, 0xf5c078, 0x15382d, 0xe6a6b0, 0x43354c, 0x344cbb, 0xffc442, 0x336953,
                0x152338, 0xcb5542,
            ][i]
            let ink = [3, 5, 8].contains(i) ? color(0x1d2541) : color(0xfff7dd)
            color(bg).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: 0, width: 480, height: 720)).fill()
            for j in 0..<18 {
                let r = CGFloat(28 + j * 10)
                let x = 245 + 54 * cos(CGFloat(i) + Double(j) * 0.11)
                ink.withAlphaComponent(0.46).setStroke()
                let line = NSBezierPath(ovalIn: NSRect(x: x - r, y: 302 - r, width: r * 2, height: r * 2))
                line.lineWidth = 2
                line.stroke()
            }
            let disc = NSBezierPath(ovalIn: .init(x: 108, y: 162, width: 184, height: 184))
            color([0xffc769, 0xed9780, 0x241938, 0xe15023, 0xbae485, 0xd95634][i % 6]).setFill()
            disc.fill()
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            for (text, size, y) in [(name, 54.0, 480.0), (author.uppercased(), 21, 0)] {
                (text as NSString).draw(
                    in: NSRect(x: 25, y: y, width: 430, height: y == 0 ? 70 : 178),
                    withAttributes: [
                        .font: NSFont(name: y == 0 ? "HelveticaNeue-Medium" : "Georgia-Bold", size: size)!,
                        .foregroundColor: ink, .paragraphStyle: style, .kern: y == 0 ? 3 : 0,
                    ])
            }
        }
        write("mimetype", "application/epub+zip")
        write(
            "META-INF/container.xml",
            "<container version=\"1.0\" xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\"><rootfiles><rootfile full-path=\"main.opf\" media-type=\"application/oebps-package+xml\"/></rootfiles></container>"
        )
        let manifest = (1...4).map { "<item id='c\($0)' href='c\($0).xhtml' media-type='application/xhtml+xml'/>" }
            .joined()
        let spine = (1...4).map { "<itemref idref='c\($0)'/>" }.joined()
        write(
            "main.opf",
            "<package version='3.0' unique-identifier='id' xmlns='http://www.idpf.org/2007/opf'><metadata xmlns:dc='http://purl.org/dc/elements/1.1/'><dc:title>\(name)</dc:title><dc:identifier id='id'>urn:librune:sample:\(i)</dc:identifier><dc:creator>\(author)</dc:creator><dc:language>\(i==10 ? "uk":i==11 ? "ru":"en")</dc:language></metadata><manifest><item id='cover' href='art.png' media-type='image/png' properties='cover-image'/>\(manifest)</manifest><spine>\(spine)</spine></package>"
        )
        for index in 1...4 {
            let prose = (1...14).map {
                "<p>\($0). The lantern moved slowly across the observatory wall. Mira marked the time and turned the brass ring a fraction to the left. Море сегодня тихое. Небо над річкою ясне.</p>"
            }.joined()
            write(
                "c\(index).xhtml",
                "<html xmlns='http://www.w3.org/1999/xhtml'><head><title>Chapter \(index)</title></head><body><h1>Chapter \(index)</h1>\(prose)</body></html>"
            )
        }
        let job = Process()
        job.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        job.currentDirectoryURL = dir
        job.arguments =
            ["-q", "-0", "../Examples/\(i).epub", "mimetype", "META-INF/container.xml", "main.opf", "art.png"]
            + (1...4).map { "c\($0).xhtml" }
        try! job.run()
        job.waitUntilExit()
    }
}
