import AppKit

// The same two transparent lockups are used in the app and its brand package.
func shapes(_ base: String) throws -> String {
    let source = try String(contentsOfFile: "Art/\(base).svg", encoding: .utf8)
    return source.components(separatedBy: "</title>")[1].components(separatedBy: "</svg>")[0]
}
let output = URL(fileURLWithPath: "build/Librune-Brand", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let mark = try shapes("Mark")
let lettering = try shapes("Librune")
for dark in [true, false] {
    var symbol = mark
    if !dark {
        for (from, to) in [
            ("#fffdf3", "#1a1342"), ("#fff1cd", "#422993"), ("#ffab61", "#7952d4"),
            ("#fff6ec", "#6441bf"), ("#ebdafa", "#9d7ede"), ("#fff8d7", "#ffab35"), ("#ffba58", "#da532c"),
            ("#ffedb5", "#ffb538"), ("#ffad58", "#fa782a"),
        ] {
            symbol = symbol.replacingOccurrences(of: from, with: to)
        }
    }
    let type = lettering.replacingOccurrences(of: "#19152e", with: dark ? "#fff2de" : "#19152e")
    let document = """
        <svg xmlns="http://www.w3.org/2000/svg" width="1600" height="400" viewBox="0 0 1600 400">
          <title>Librune</title>
          <g transform="scale(0.78125)">\(symbol)</g>
          <g transform="translate(417 29) scale(1.15)">\(type)</g>
        </svg>
        """
    let base = output.appendingPathComponent(dark ? "Librune-on-dark" : "Librune-on-light")
    try document.write(to: base.appendingPathExtension("svg"), atomically: true, encoding: .utf8)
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
