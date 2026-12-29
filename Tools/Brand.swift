import AppKit

// After editing Art/Mark.svg or Art/Librune.svg, regenerate the app and site assets together.
// Run swift Tools/Art.swift followed by swift Tools/Brand.swift --website from the project root.
func shapes(_ base: String) throws -> String {
    let source = try String(contentsOfFile: "Art/\(base).svg", encoding: .utf8)
    return source.components(separatedBy: "</title>")[1].components(separatedBy: "</svg>")[0]
}
let output = URL(fileURLWithPath: "build/Librune-Brand", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let updateWebsite = CommandLine.arguments.contains("--website")
let assets = URL(fileURLWithPath: "Website/assets", isDirectory: true)
let mark = try shapes("Mark")
let lettering = try shapes("Librune")
for dark in [true, false] {
    var symbol = mark
    if !dark {
        for (from, to) in [
            ("#ffe191", "#b46514"), ("#ffce63", "#a0500c"), ("#f6b94a", "#733005"),
        ] {
            symbol = symbol.replacingOccurrences(of: from, with: to)
        }
    }
    let type = lettering.replacingOccurrences(of: "#111631", with: dark ? "#fff9e9" : "#111631")
    let document = """
        <svg xmlns="http://www.w3.org/2000/svg" width="1600" height="400" viewBox="0 0 1600 400">
          <title>Librune</title>
          <g transform="translate(0 -23) scale(0.88)">\(symbol)</g>
          <g transform="translate(477 25) scale(0.88)">\(type)</g>
        </svg>
        """
    let base = output.appendingPathComponent(dark ? "Librune-on-dark" : "Librune-on-light")
    try document.write(to: base.appendingPathExtension("svg"), atomically: true, encoding: .utf8)
    if updateWebsite {
        let filename = dark ? "logo.svg" : "logo-light.svg"
        try document.write(to: assets.appendingPathComponent(filename), atomically: true, encoding: .utf8)
    }
    let image = NSImage(data: Data(document.utf8))!
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 3200, pixelsHigh: 800, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(x: 0, y: 0, width: 3200, height: 800))
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: base.appendingPathExtension("png"))
}
for asset in ["Art/Librune.svg", "Art/Mark.svg", ".build/icon.png", ".build/Mark.png", ".build/Librune.png"] {
    let url = URL(fileURLWithPath: asset)
    try Data(contentsOf: url).write(to: output.appendingPathComponent(url.lastPathComponent), options: .atomic)
}

if updateWebsite {
    let favicon = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
          <title>Librune</title>
          <rect width="512" height="512" rx="114" fill="#0c1230"/>
          <g transform="translate(52 36) scale(0.84)">\(mark)</g>
        </svg>
        """
    try favicon.write(to: assets.appendingPathComponent("mark.svg"), atomically: true, encoding: .utf8)
}
