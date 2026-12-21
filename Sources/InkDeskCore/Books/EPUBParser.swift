import Foundation
import ZIPFoundation

enum EPUBParser {
    static let invalid = BookError(L10n.invalidBook)
    static let tooLarge = BookError(L10n.tooLarge)

    static func entries(_ raw: Data, take: (String) -> Bool) throws -> [String: Data] {
        guard !raw.isEmpty else { throw invalid }
        guard raw.count <= 120 * 1024 * 1024 else { throw tooLarge }
        do {
            let archive = try ZIPFoundation.Archive(data: raw, accessMode: .read)
            var total: UInt64 = 0
            var paths = Set<String>()
            var result = [String: Data]()
            for entry in archive {
                try Task.checkCancellation()
                let key = entry.path
                guard paths.count < 25_000, key.utf8.count <= 2048 else { throw tooLarge }
                guard !key.isEmpty, !key.hasPrefix("/"), !key.contains("\\"), !key.contains("\0"),
                    !key.split(separator: "/").contains(".."), paths.insert(key).inserted
                else { throw invalid }
                if entry.type == .directory { continue }
                guard entry.type == .file else { throw invalid }

                let length = entry.uncompressedSize
                guard length <= 120 * 1024 * 1024 else { throw tooLarge }
                total += length
                guard total <= 384 * 1024 * 1024 else { throw tooLarge }
                guard take(key) else { continue }
                guard length <= 16 * 1024 * 1024 else { throw tooLarge }

                // Limit actual output as well as the sizes advertised in the ZIP directory.
                var file = Data()
                let checksum = try archive.extract(entry) { chunk in
                    try Task.checkCancellation()
                    guard chunk.count <= Int(length) - file.count else { throw invalid }
                    file.append(chunk)
                }
                guard file.count == Int(length), checksum == entry.checksum else { throw invalid }
                result[key] = file
            }
            return result
        } catch is ZIPFoundation.Archive.ArchiveError {
            throw invalid
        }
    }

    static func resolve(_ relative: String, against document: String) -> String {
        let clean = relative.components(separatedBy: "#")[0].components(separatedBy: "?")[0]
        let decoded = clean.removingPercentEncoding ?? clean
        if decoded.isEmpty { return document }
        var parts = decoded.hasPrefix("/") ? [] : document.split(separator: "/").dropLast().map(String.init)
        for p in decoded.split(separator: "/") {
            if p == ".." {
                guard !parts.isEmpty else { return "" }
                parts.removeLast()
            } else if p != "." {
                parts.append(String(p))
            }
        }
        return parts.joined(separator: "/")
    }
    static func xml(_ data: Data?, html: Bool = false) throws -> XMLDocument {
        guard let data, let s = String(data: data, encoding: .utf8),
            s.range(of: "<!ENTITY", options: .caseInsensitive) == nil
        else { throw invalid }
        let raw = s.replacingOccurrences(of: "&nbsp;", with: "&#160;")
        if let doc = try? XMLDocument(xmlString: raw, options: [.nodeLoadExternalEntitiesNever]) {
            return doc
        }
        if html {
            return try XMLDocument(
                xmlString: raw, options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever])
        }
        throw invalid
    }
    static func nodes(_ doc: XMLNode, _ name: String) -> [XMLElement] {
        (try? doc.nodes(forXPath: ".//*[local-name()='\(name)']"))?.compactMap { $0 as? XMLElement } ?? []
    }
    static func text(_ node: XMLNode?, depth: Int = 0) -> String {
        guard let node, depth < 100 else { return "" }
        if node.kind == .text { return node.stringValue ?? "" }
        let tag = node.localName?.lowercased() ?? ""
        if ["script", "style", "iframe", "svg", "object", "head", "noscript"].contains(tag) { return "" }
        let body = (node.children ?? []).map { text($0, depth: depth + 1) }.joined()
        return body
            + (["br", "p", "div", "h1", "h2", "h3", "h4", "li", "section", "tr", "blockquote"].contains(tag)
                ? "\n" : "")
    }
    static func parse(_ raw: Data, fallback: String, id: String) throws -> (Volume, [String]) {
        let files = try entries(raw) {
            ["xml", "opf", "ncx", "html", "htm", "xhtml"].contains(
                ($0 as NSString).pathExtension.lowercased())
        }
        let container = try xml(files["META-INF/container.xml"])
        guard let opf = nodes(container, "rootfile").first?.attribute(forName: "full-path")?.stringValue
        else { throw invalid }
        let package = try xml(files[opf])
        let title =
            nodes(package, "title").first?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let author = nodes(package, "creator").first?.stringValue ?? ""
        var items = [String: String]()
        var labels = [String: String]()
        for item in nodes(package, "item") {
            guard let name = item.attribute(forName: "id")?.stringValue,
                let link = item.attribute(forName: "href")?.stringValue
            else { continue }
            let path = resolve(link, against: opf)
            items[name] = path
            if item.attribute(forName: "properties")?.stringValue?.split(separator: " ").contains("nav")
                == true, let nav = try? xml(files[path], html: true)
            {
                let groups = nodes(nav, "nav")
                let toc =
                    groups.first { $0.attribute(forName: "epub:type")?.stringValue == "toc" } ?? groups.first
                if let toc {
                    for link in nodes(toc, "a") {
                        if let href = link.attribute(forName: "href")?.stringValue, let t = link.stringValue {
                            let dest = resolve(href, against: path)
                            if labels[dest] == nil { labels[dest] = t }
                        }
                    }
                }
            }
            if path.lowercased().hasSuffix(".ncx"), let ncx = try? xml(files[path]) {
                for point in nodes(ncx, "navPoint") {
                    guard let href = nodes(point, "content").first?.attribute(forName: "src")?.stringValue,
                        let name = nodes(point, "text").first?.stringValue
                    else { continue }
                    let dest = resolve(href, against: path)
                    if labels[dest] == nil { labels[dest] = name }
                }
            }
        }
        var chapters = [Volume.Section]()
        var texts = [String]()
        for (n, ref) in nodes(package, "itemref").enumerated() {
            try Task.checkCancellation()
            guard let path = items[ref.attribute(forName: "idref")?.stringValue ?? ""],
                let doc = try? xml(files[path], html: true), let body = nodes(doc, "body").first
            else { continue }
            let value = text(body).components(separatedBy: .newlines).map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }.filter { !$0.isEmpty }.joined(separator: "\n")
            guard !value.isEmpty else { continue }
            let header =
                labels[path] ?? nodes(body, "h1").first?.stringValue ?? nodes(body, "h2").first?.stringValue
                ?? nodes(doc, "title").first?.stringValue ?? ""
            let label = header.trimmingCharacters(in: .whitespacesAndNewlines)
            chapters.append(
                .init(
                    label: label.isEmpty
                        ? L10n.chapterNumber(String(describing: n + 1)) : String(label.prefix(120)),
                    href: path, spine: n))
            texts.append(value)
        }
        guard !chapters.isEmpty else { throw invalid }
        return (
            Volume(id: id, title: title.isEmpty ? fallback : title, author: author, chapters: chapters), texts
        )
    }
}
