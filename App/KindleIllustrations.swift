import Foundation
import ImageIO
import UniformTypeIdentifiers

extension PackageBook {
    // Limit the workaround to a single full-frame raster cover. Crops, text,
    // paths, and transforms need their original SVG coordinate system.
    private func flattenCover(_ doc: XMLDocument, page: String) throws -> Bool {
        let ns = "http://www.w3.org/2000/svg"
        guard let cover,
            let frame = try doc.nodes(forXPath: "//*[local-name()='body']/*[local-name()='svg']").first as? XMLElement,
            frame.uri == ns, !(frame.prefix ?? "").isEmpty,
            (frame.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            (frame.attributes ?? []).allSatisfy({ ["id", "class", "viewBox"].contains($0.name ?? "") }),
            let parent = frame.parent as? XMLElement,
            parent.children?.compactMap({ $0 as? XMLElement }).count == 1,
            (parent.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            let diagram = frame.children?.compactMap({ $0 as? XMLElement }), diagram.count == 1,
            let image = diagram.first, image.localName == "image", image.uri == ns,
            (image.children ?? []).isEmpty,
            (image.attributes ?? []).allSatisfy({ ["href", "width", "height"].contains($0.localName ?? "") }),
            let ref = image.attributes?.first(where: { $0.localName == "href" })?.stringValue,
            !ref.contains(":"), !ref.contains("#"), Self.path(ref, relativeTo: page) == cover,
            ["jpg", "jpeg", "png"].contains((cover as NSString).pathExtension.lowercased())
        else { return false }
        if let box = frame.attribute(forName: "viewBox")?.stringValue {
            let dims = box.split { $0.isWhitespace || $0 == "," }.map(String.init)
            guard dims.count == 4, dims[0] == "0", dims[1] == "0",
                dims[2] == image.attribute(forName: "width")?.stringValue,
                dims[3] == image.attribute(forName: "height")?.stringValue
            else { return false }
        }
        let img = XMLElement(name: "img", uri: "http://www.w3.org/1999/xhtml")
        for (key, value) in [
            ("src", ref), ("alt", ""), ("style", "max-width:100%;height:auto"),
            ("id", frame.attribute(forName: "id")?.stringValue),
            ("class", frame.attribute(forName: "class")?.stringValue),
        ] {
            if let value, let attr = XMLNode.attribute(withName: key, stringValue: value) as? XMLNode {
                img.addAttribute(attr)
            }
        }
        parent.replaceChild(at: frame.index, with: img)
        return true
    }

    // Only indexed, static PNG illustrations. Check actual chunks rather
    // than searching compressed pixel data for strings such as tRNS.
    private static func indexedJPEG(_ data: Data) -> Data? {
        guard data.count > 33, data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]), data[25] == 3 else { return nil }
        func uint(_ i: Int) -> Int { data[i..<(i + 4)].reduce(0) { ($0 << 8) | Int($1) } }
        let width = uint(16)
        let height = uint(20)
        guard (1...16384).contains(width), (1...16384).contains(height), width * height <= 24_000_000 else {
            return nil
        }
        var offset = 8
        while offset + 12 <= data.count {
            let type = String(decoding: data[offset + 4..<offset + 8], as: UTF8.self)
            if type == "tRNS" || type == "acTL" { return nil }
            if type == "IDAT" { break }
            offset += 12 + uint(offset)
        }
        let bytes = NSMutableData()
        guard let src = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(src) == 1,
            CGImageSourceGetStatus(src) == .statusComplete,
            let image = CGImageSourceCreateImageAtIndex(src, 0, nil), image.width == width, image.height == height,
            let dest = CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.96] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? bytes as Data : nil
    }

    // Keep resources used indirectly (CSS, srcset, scripts, etc.) untouched.
    // Only rename PNGs when every occurrence is a direct local img source.
    func kindleIllustrations() throws -> [String: (name: String, data: Data)] {
        let items = try xml.nodes(forXPath: "//*[local-name()='manifest']/*[local-name()='item']")
        var candidates: [String: XMLElement] = [:]
        var html = Set(pages)
        var auxiliary = Set<String>()
        for case let item as XMLElement in items {
            guard let ref = item.attribute(forName: "href")?.stringValue, !ref.contains(":") else { continue }
            let name = Self.path(ref, relativeTo: package)
            let type = item.attribute(forName: "media-type")?.stringValue ?? ""
            if type == "image/png", ref.lowercased().hasSuffix(".png"), archive[name] != nil,
                archive[name + ".jpg"] == nil
            {
                candidates[name] = item
            } else if ["application/xhtml+xml", "text/html"].contains(type) {
                html.insert(name)
            } else if type.hasPrefix("text/") || type.contains("xml") || type.contains("javascript") {
                auxiliary.insert(name)
            }
        }
        guard !candidates.isEmpty || cover != nil else { return [:] }
        var docs: [String: XMLDocument] = [:]
        var links: [String: [(String, XMLNode)]] = [:]
        var changed = Set<String>()
        var other = ""
        var parsedBytes = 0
        let resources = candidates.isEmpty ? Set(pages.prefix(1)) : html.union(auxiliary)
        for name in resources where archive[name] != nil {
            guard let data = try? archive.read(name, max: 12_000_000),
                let text = String(data: data, encoding: .utf8)
            else {
                candidates.removeAll()
                continue
            }
            guard text.contains(":svg") || (!candidates.isEmpty && text.localizedCaseInsensitiveContains(".png"))
            else { continue }
            // Retain a bounded set of DOMs while collecting shared image references.
            parsedBytes += data.count
            if parsedBytes > 48_000_000 {
                candidates.removeAll()
                continue
            }
            guard html.contains(name), let doc = try? Self.document(data),
                try doc.nodes(forXPath: "//*[@xml:base] | //*[local-name()='base']").isEmpty
            else {
                other += text
                continue
            }
            if try flattenCover(doc, page: name) { changed.insert(name) }
            docs[name] = doc
            var remaining = text
            for src in try doc.nodes(forXPath: "//*[local-name()='img']/@src") {
                guard let ref = src.stringValue, !ref.contains(":"), ref.lowercased().hasSuffix(".png") else {
                    continue
                }
                let path = Self.path(ref, relativeTo: name)
                guard candidates[path] != nil else { continue }
                links[path, default: []].append((name, src))
                if let range = remaining.range(of: ref) { remaining.removeSubrange(range) }
            }
            if remaining.localizedCaseInsensitiveContains(".png") { other += remaining }
        }
        var changes: [String: (name: String, data: Data)] = [:]
        let indirect = other.removingPercentEncoding ?? other
        var jpegBytes = 0
        for (path, uses) in links {
            guard let item = candidates[path], !indirect.contains((path as NSString).lastPathComponent),
                let data = try? archive.read(path), let jpeg = autoreleasepool(invoking: { Self.indexedJPEG(data) })
            else { continue }
            jpegBytes += jpeg.count
            // Oversized illustrated books can exceed RAM. Keep the remaining
            // bytes file-backed only for the lifetime of the staging archive.
            let payload: Data
            if jpegBytes > 64_000_000 {
                let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try jpeg.write(to: scratch, options: .withoutOverwriting)
                defer { try? FileManager.default.removeItem(at: scratch) }
                payload = try Data(contentsOf: scratch, options: .alwaysMapped)
            } else {
                payload = jpeg
            }
            item.attribute(forName: "href")?.stringValue?.append(".jpg")
            item.attribute(forName: "media-type")?.stringValue = "image/jpeg"
            changes[path] = (path + ".jpg", payload)
            for (name, src) in uses {
                src.stringValue?.append(".jpg")
                changed.insert(name)
            }
        }
        for name in changed {
            guard let doc = docs[name] else { throw Failure(L("Conversion failed")) }
            let bytes = doc.xmlData(options: [.nodeCompactEmptyElement])
            guard try Self.document(bytes).rootElement()?.stringValue == doc.rootElement()?.stringValue else {
                throw Failure(L("Conversion failed"))
            }
            changes[name] = (name, bytes)
        }
        return changes
    }
}
