import Foundation

enum AppUpdater {
    static let repoOwner = "Mutsum1-WY"
    static let repoName = "MU-WORKBENCH"
    static let repoURL = "https://github.com/\(repoOwner)/\(repoName)"
    static let apiLatestURL = "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest"
    static let releasesPageURL = "\(repoURL)/releases/latest"

    static var currentVersionName: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.34.2"
    }

    static var currentVersionCode: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "50"
    }

    struct ReleaseInfo: Equatable {
        var tagName: String
        var versionName: String
        var title: String
        var notes: String
        var publishedDate: String
        var htmlUrl: String
    }

    static func normalizeVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
        if let idx = s.firstIndex(where: { $0 == "-" || $0 == "+" }) {
            s = String(s[..<idx])
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func compareVersions(remote: String, local: String) -> Int {
        let rParts = normalizeVersion(remote).split(separator: ".").map { Int($0) ?? 0 }
        let lParts = normalizeVersion(local).split(separator: ".").map { Int($0) ?? 0 }
        let len = max(rParts.count, lParts.count)
        for i in 0..<len {
            let rv = i < rParts.count ? rParts[i] : 0
            let lv = i < lParts.count ? lParts[i] : 0
            if rv != lv { return rv < lv ? -1 : 1 }
        }
        return 0
    }

    static func isNewer(remote: String, local: String) -> Bool {
        compareVersions(remote: remote, local: local) > 0
    }

    static func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "" }
        if bytes >= 1024 * 1024 {
            return String(format: "%.1f MB", Double(bytes) / (1024.0 * 1024.0))
        }
        if bytes >= 1024 {
            return String(format: "%.0f KB", Double(bytes) / 1024.0)
        }
        return "\(bytes) B"
    }

    static func fetchLatestRelease() async throws -> ReleaseInfo {
        var req = URLRequest(url: URL(string: apiLatestURL)!, timeoutInterval: 10)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("MU-WORKBENCH-iOS", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(domain: "AppUpdater", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        let obj = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let tag = ((obj["tag_name"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let ver = normalizeVersion(tag)
        let title = ((obj["name"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = ((obj["body"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let pub = String(((obj["published_at"] as? String) ?? "").prefix(10))
        let html = ((obj["html_url"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return ReleaseInfo(
            tagName: tag,
            versionName: ver,
            title: title.isEmpty ? tag : title,
            notes: notes,
            publishedDate: pub,
            htmlUrl: html.isEmpty ? releasesPageURL : html
        )
    }
}
