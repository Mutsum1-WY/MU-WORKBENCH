import Foundation

enum WeijianClient {
    static let baseURL = "https://59.110.42.2"

    struct Meta: Equatable {
        var campuses: [String]
        var areaTypes: [String]
        var categories: [String]
        var totalCount: Int
        var campusCounts: [String: Int]
    }

    struct FoodItem: Identifiable, Equatable {
        var id: Int
        var name: String
        var campus: String
        var areaType: String
        var location: String
        var category: String
        var avgPrice: Int?
        var rating: Int
        var openHours: String
        var recommendedDishes: String
        var tags: [String]
        var description: String
        var images: [String]
        var lat: Double?
        var lng: Double?
        var submitterName: String
        var likesCount: Int
        var createdAt: String
    }

    struct FoodsPage {
        var total: Int
        var page: Int
        var pageSize: Int
        var items: [FoodItem]
    }

    struct SubmitRequest {
        var name: String
        var campus: String
        var areaType: String
        var category: String
        var location: String
        var avgPrice: String = ""
        var rating: Int = 5
        var openHours: String = ""
        var submitterName: String = ""
        var recommendedDishes: String = ""
        var tags: String = ""
        var description: String = ""
    }

    enum SortOption: String, CaseIterable, Identifiable {
        case latest, likes, rating, priceAsc = "price_asc", priceDesc = "price_desc"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .latest: return "最新收录"
            case .likes: return "点赞最多"
            case .rating: return "评分最高"
            case .priceAsc: return "人均从低到高"
            case .priceDesc: return "人均从高到低"
            }
        }
    }

    static func resolveUrl(_ pathOrUrl: String) -> String {
        let s = pathOrUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return baseURL }
        if s.hasPrefix("http://") || s.hasPrefix("https://") { return s }
        return s.hasPrefix("/") ? "\(baseURL)\(s)" : "\(baseURL)/\(s)"
    }

    static func webUrl(foodId: Int? = nil) -> String {
        if let foodId, foodId > 0 { return "\(baseURL)/?food=\(foodId)" }
        return baseURL
    }

    static func fetchMeta() async throws -> Meta {
        let data = try await getData("\(baseURL)/api/meta")
        let o = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let campuses = (o["campuses"] as? [String]) ?? []
        let areaTypes = (o["area_types"] as? [String]) ?? []
        let categories = (o["categories"] as? [String]) ?? []
        let counts = (o["counts"] as? [String: Any]) ?? [:]
        let total = (counts["total"] as? NSNumber)?.intValue ?? 0
        var map: [String: Int] = [:]
        for c in campuses {
            if let v = (counts[c] as? NSNumber)?.intValue { map[c] = v }
        }
        return Meta(campuses: campuses, areaTypes: areaTypes, categories: categories, totalCount: total, campusCounts: map)
    }

    static func fetchFoods(
        campus: String = "",
        areaType: String = "",
        category: String = "",
        query: String = "",
        sort: String = "latest",
        page: Int = 1,
        pageSize: Int = 24
    ) async throws -> FoodsPage {
        var comps = URLComponents(string: "\(baseURL)/api/foods")!
        comps.queryItems = [
            URLQueryItem(name: "campus", value: campus),
            URLQueryItem(name: "area_type", value: areaType),
            URLQueryItem(name: "category", value: category),
            URLQueryItem(name: "q", value: query.trimmingCharacters(in: .whitespacesAndNewlines)),
            URLQueryItem(name: "sort", value: sort),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "page_size", value: "\(pageSize)")
        ]
        let data = try await getData(comps.url!.absoluteString)
        let o = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let arr = (o["items"] as? [[String: Any]]) ?? []
        let items = arr.map(parseFoodItem)
        return FoodsPage(
            total: (o["total"] as? NSNumber)?.intValue ?? items.count,
            page: (o["page"] as? NSNumber)?.intValue ?? page,
            pageSize: (o["page_size"] as? NSNumber)?.intValue ?? pageSize,
            items: items
        )
    }

    static func fetchFoodDetail(id: Int) async throws -> FoodItem {
        let data = try await getData("\(baseURL)/api/foods/\(id)")
        let o = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return parseFoodItem(o)
    }

    static func fetchRandom(
        campus: String = "",
        areaType: String = "",
        category: String = "",
        query: String = ""
    ) async throws -> FoodItem? {
        var comps = URLComponents(string: "\(baseURL)/api/foods/random")!
        comps.queryItems = [
            URLQueryItem(name: "campus", value: campus),
            URLQueryItem(name: "area_type", value: areaType),
            URLQueryItem(name: "category", value: category),
            URLQueryItem(name: "q", value: query.trimmingCharacters(in: .whitespacesAndNewlines))
        ]
        let data = try await getData(comps.url!.absoluteString)
        let o = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let arr = (o["items"] as? [[String: Any]]) ?? []
        return arr.first.map(parseFoodItem)
    }

    static func likeFood(id: Int) async throws -> Int {
        var req = URLRequest(url: URL(string: "\(baseURL)/api/foods/\(id)/like")!, timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, resp) = try await URLSession.shared.data(for: req)
        try checkHttp(resp, data: data)
        let o = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return (o["likes_count"] as? NSNumber)?.intValue ?? 0
    }

    static func submitFood(_ sub: SubmitRequest) async throws -> Int {
        let boundary = "----MuWorkbenchBoundary\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        var fields: [(String, String)] = [
            ("name", sub.name.trimmingCharacters(in: .whitespacesAndNewlines)),
            ("campus", sub.campus.trimmingCharacters(in: .whitespacesAndNewlines)),
            ("area_type", sub.areaType.trimmingCharacters(in: .whitespacesAndNewlines)),
            ("category", sub.category.trimmingCharacters(in: .whitespacesAndNewlines)),
            ("location", sub.location.trimmingCharacters(in: .whitespacesAndNewlines)),
            ("rating", "\(min(max(sub.rating, 1), 5))")
        ]
        let opts: [(String, String)] = [
            ("avg_price", sub.avgPrice),
            ("open_hours", sub.openHours),
            ("submitter_name", sub.submitterName),
            ("recommended_dishes", sub.recommendedDishes),
            ("tags", sub.tags),
            ("description", sub.description)
        ]
        for (k, v) in opts {
            let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { fields.append((k, t)) }
        }
        var body = Data()
        for (k, v) in fields {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(k)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(v)\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: URL(string: "\(baseURL)/api/submissions")!, timeoutInterval: 12)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = body
        let (data, resp) = try await URLSession.shared.data(for: req)
        try checkHttp(resp, data: data)
        let o = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return (o["id"] as? NSNumber)?.intValue ?? 0
    }

    private static func parseFoodItem(_ o: [String: Any]) -> FoodItem {
        let tagsArr = (o["tags"] as? [String])?.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? []
        let tags: [String] = !tagsArr.isEmpty
            ? tagsArr
            : ((o["tags_text"] as? String) ?? "")
                .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " })
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        let imgs = ((o["images"] as? [String]) ?? []).map(resolveUrl)
        return FoodItem(
            id: (o["id"] as? NSNumber)?.intValue ?? 0,
            name: (o["name"] as? String) ?? "",
            campus: (o["campus"] as? String) ?? "",
            areaType: (o["area_type"] as? String) ?? "",
            location: (o["location"] as? String) ?? "",
            category: (o["category"] as? String) ?? "",
            avgPrice: (o["avg_price"] as? NSNumber)?.intValue,
            rating: min(max((o["rating"] as? NSNumber)?.intValue ?? 5, 1), 5),
            openHours: (o["open_hours"] as? String) ?? "",
            recommendedDishes: (o["recommended_dishes"] as? String) ?? "",
            tags: tags,
            description: (o["description"] as? String) ?? "",
            images: imgs,
            lat: (o["lat"] as? NSNumber)?.doubleValue,
            lng: (o["lng"] as? NSNumber)?.doubleValue,
            submitterName: (o["submitter_name"] as? String) ?? "",
            likesCount: (o["likes_count"] as? NSNumber)?.intValue ?? 0,
            createdAt: (o["created_at"] as? String) ?? ""
        )
    }

    private static func getData(_ urlStr: String) async throws -> Data {
        var req = URLRequest(url: URL(string: urlStr)!, timeoutInterval: 10)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, resp) = try await URLSession.shared.data(for: req)
        try checkHttp(resp, data: data)
        return data
    }

    private static func checkHttp(_ resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200...299).contains(http.statusCode) else {
            let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
            let detail = (obj?["detail"] as? String) ?? ""
            throw NSError(domain: "Weijian", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: detail.isEmpty ? "HTTP \(http.statusCode)" : detail
            ])
        }
    }
}
