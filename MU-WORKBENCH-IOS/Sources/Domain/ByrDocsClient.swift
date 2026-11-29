import Foundation

enum ByrDocsClient {
    static let api = "https://search.byrdocs.org/api/search"
    static let urlStar = "https://github.com/byrdocs/byrdocs-archive"
    static let urlPublish = "https://publish.byrdocs.org"
    static let urlAbout = "https://byrdocs.org/about"

    struct Stats {
        var book: Int
        var test: Int
        var doc: Int
        var total: Int { book + test + doc }
    }

    enum DocType: String, CaseIterable, Identifiable {
        case all, test, book, doc
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: return "全部"
            case .test: return "试题"
            case .book: return "教材"
            case .doc: return "复习资料"
            }
        }
    }

    struct Item: Identifiable, Equatable {
        var id: String
        var type: String
        var title: String
        var meta: [String]
        var fileType: String
        var sizeText: String
        var url: String
        var wikiUrl: String
        var isWiki: Bool
    }

    struct Result {
        var total: Int
        var items: [Item]
        var used: String
    }

    static func stats() async throws -> Stats {
        let body: [String: Any] = [
            "keyword": "",
            "jmespath": "{b: length([?type=='book']), t: length([?type=='test']), d: length([?type=='doc'])}",
            "limit": 1
        ]
        let o = try await post(body)
        let first = ((o["results"] as? [[String: Any]]) ?? []).first ?? [:]
        return Stats(
            book: (first["b"] as? NSNumber)?.intValue ?? 0,
            test: (first["t"] as? NSNumber)?.intValue ?? 0,
            doc: (first["d"] as? NSNumber)?.intValue ?? 0
        )
    }

    static func norm(_ q: String) -> String {
        q.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "(", with: "（")
            .replacingOccurrences(of: ")", with: "）")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    static func relax(_ q: String) -> String {
        var s = norm(q).split(whereSeparator: { $0 == "：" || $0 == ":" }).first.map(String.init) ?? ""
        s = s.replacingOccurrences(of: #"（[^）]*）"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"[0-9０-９ⅠⅡⅢⅣIVX]+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        return s
    }

    static func search(q: String, type: DocType, limit: Int = 30) async throws -> Result {
        let exact = norm(q)
        let r = try await request(keyword: exact, type: type, limit: limit)
        let loose = relax(q)
        if r.total > 0 || loose.isEmpty || loose == exact {
            return Result(total: r.total, items: r.items, used: exact)
        }
        let r2 = try await request(keyword: loose, type: type, limit: limit)
        return r2.total > 0 ? Result(total: r2.total, items: r2.items, used: loose) : Result(total: r.total, items: r.items, used: exact)
    }

    private static func request(keyword: String, type: DocType, limit: Int) async throws -> Result {
        var body: [String: Any] = ["keyword": keyword, "limit": limit]
        if type != .all { body["type"] = type.rawValue }
        let o = try await post(body)
        let total = (o["estimatedTotalHits"] as? NSNumber)?.intValue ?? (o["totalHits"] as? NSNumber)?.intValue ?? 0
        let hits = (o["hits"] as? [[String: Any]]) ?? []
        var items: [Item] = []
        for h in hits {
            let id = (h["id"] as? String) ?? UUID().uuidString
            let t = (h["type"] as? String) ?? "doc"
            let title = (h["title"] as? String) ?? (h["name"] as? String) ?? "未命名资料"
            var meta: [String] = []
            if let courses = h["courses"] as? [String] { meta.append(contentsOf: courses.prefix(2)) }
            if let year = h["year"] as? String, !year.isEmpty { meta.append(year) }
            if let authors = h["authors"] as? [String], !authors.isEmpty { meta.append(authors.joined(separator: "、")) }
            let ft = ((h["filetype"] as? String) ?? (h["fileType"] as? String) ?? "").uppercased()
            let url = (h["url"] as? String) ?? "https://byrdocs.org/files/\(id)"
            let wikiUrl = (h["wikiUrl"] as? String) ?? ""
            let isWiki = (h["isWiki"] as? Bool) ?? (ft.isEmpty && !wikiUrl.isEmpty)
            let sizeBytes = (h["size"] as? NSNumber)?.int64Value ?? 0
            let sizeText = sizeBytes > 0 ? AppUpdater.formatBytes(sizeBytes) : ""
            items.append(Item(id: id, type: t, title: title, meta: meta, fileType: ft, sizeText: sizeText, url: url, wikiUrl: wikiUrl, isWiki: isWiki))
        }
        return Result(total: max(total, items.count), items: items, used: keyword)
    }

    private static func post(_ body: [String: Any]) async throws -> [String: Any] {
        var req = URLRequest(url: URL(string: api)!, timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(domain: "ByrDocs", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }
}
