import Foundation

struct Listing: Identifiable {
    var id: URL { destination }
    var title: String
    var author: String
    var destination: URL
    var format: String?
}
enum Discovery {
    static func address(_ raw: String, origin: URL? = nil) throws -> URL {
        guard let url = URL(string: raw, relativeTo: origin)?.absoluteURL, url.scheme == "https",
            url.host != nil, url.user == nil, url.password == nil
        else { throw Failure(L("Enter an HTTPS address")) }
        return url
    }
    static func data(_ url: URL, limit: Int = 6_000_000) async throws -> Data {
        guard url.scheme == "https" else { throw Failure(L("Enter an HTTPS address")) }
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (file, response) = try await session.download(for: URLRequest(url: url, timeoutInterval: 45))
        defer { try? FileManager.default.removeItem(at: file) }
        guard let http = response as? HTTPURLResponse, http.url?.scheme == "https", 200..<300 ~= http.statusCode,
            (try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max) <= limit
        else { throw Failure(L("Download failed")) }
        return try Data(contentsOf: file)
    }
    static func listings(_ input: Data, base: URL) throws -> [Listing] {
        let doc = try PackageBook.document(input)
        let nodes = try doc.nodes(forXPath: "/*[local-name()='feed']/*[local-name()='entry']")
        var items: [Listing] = []
        func link(_ node: XMLNode, _ rel: String) -> [XMLElement] {
            (try? node.nodes(forXPath: "./*[local-name()='link' and \(rel)]") as? [XMLElement]) ?? []
        }
        for entry in nodes {
            let title = try entry.nodes(forXPath: "./*[local-name()='title']").first?.stringValue ?? ""
            let author =
                try entry.nodes(forXPath: "./*[local-name()='author']/*[local-name()='name']").first?.stringValue ?? ""
            for element in link(entry, "@type='application/epub+zip' or @type='application/pdf'")
                + link(entry, "contains(@type, 'application/atom+xml')")
            {
                guard let href = element.attribute(forName: "href")?.stringValue,
                    let url = try? address(href, origin: base)
                else { continue }
                let type = element.attribute(forName: "type")?.stringValue ?? ""
                let format: String? = type.contains("epub") ? "epub" : type.contains("pdf") ? "pdf" : nil
                let rel = element.attribute(forName: "rel")?.stringValue ?? ""
                if rel.contains("buy") || rel.contains("borrow") || rel.contains("sample") { continue }
                items.append(Listing(title: title, author: author, destination: url, format: format))
                break
            }
        }
        if let next = try doc.nodes(forXPath: "/*[local-name()='feed']/*[local-name()='link' and @rel='next']/@href")
            .first?.stringValue,
            let url = try? address(next, origin: base)
        {
            items.append(Listing(title: L("Next page"), author: "", destination: url))
        }
        var seen = Set<URL>()
        return items.filter { seen.insert($0.id).inserted }
    }
    static func suggestion(for book: Volume) async throws -> Volume {
        var url = URLComponents(string: "https://openlibrary.org/search.json")!
        var params = [
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "fields", value: "title,author_name,publisher,first_publish_year"),
        ]
        if !book.isbn.isEmpty {
            params.append(.init(name: "isbn", value: book.isbn))
        } else {
            params.append(.init(name: "title", value: book.title))
            if !book.author.isEmpty { params.append(.init(name: "author", value: book.author)) }
        }
        let lang = String(book.language.prefix(2))
        if lang.count == 2 { params.append(.init(name: "lang", value: lang)) }
        url.queryItems = params
        let response = try await data(url.url!)
        guard let json = try JSONSerialization.jsonObject(with: response) as? [String: Any],
            let match = (json["docs"] as? [[String: Any]])?.first
        else { throw Failure(L("No results")) }
        var revised = book
        revised.title = match["title"] as? String ?? book.title
        revised.author = (match["author_name"] as? [String])?.joined(separator: ", ") ?? book.author
        revised.publisher = (match["publisher"] as? [String])?.first ?? book.publisher
        return revised
    }
}
