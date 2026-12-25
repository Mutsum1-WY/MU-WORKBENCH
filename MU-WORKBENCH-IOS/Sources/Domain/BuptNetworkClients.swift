import Foundation
import CryptoKit

enum BuptClientError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        }
    }
}

enum BuptNetworkClients {

    private static let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
    private static let ucApi = "https://apiucloud.bupt.edu.cn"
    private static let ucBasic = "Basic c3dvcmQ6c3dvcmRfc2VjcmV0"
    private static let ucCas = "https://auth.bupt.edu.cn/authserver/login"
    private static let ucService = "https://ucloud.bupt.edu.cn/uclass"

    private static let jwBase = "https://jwgl.bupt.edu.cn"
    private static let ptBase = "http://my.bupt.edu.cn/"
    private static let ptHost = "my.bupt.edu.cn"

    private static let jwKey = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=")

    // MARK: - Cookie Jar & HTTP

    final class HostCookieJar: @unchecked Sendable {
        private var map: [String: String] = [:]
        private let lock = NSLock()

        init() {}

        init(jsonString: String) {
            guard !jsonString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let data = jsonString.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
                return
            }
            self.map = obj
        }

        func absorb(host: String, response: HTTPURLResponse) {
            let h = host.lowercased()
            let headers = response.allHeaderFields
            for (kAny, vAny) in headers {
                guard let k = kAny as? String, k.caseInsensitiveCompare("Set-Cookie") == .orderedSame,
                      let raw = vAny as? String else { continue }
                // Multiple Set-Cookie headers can be comma-joined by Foundation; split carefully on cookie boundaries
                let parts = raw.components(separatedBy: ", ")
                for part in parts {
                    let kv = part.split(separator: ";", maxSplits: 1).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
                    guard let eq = kv.firstIndex(of: "=") else { continue }
                    let name = String(kv[..<eq]).trimmingCharacters(in: .whitespaces)
                    let value = String(kv[kv.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        lock.lock()
                        map["\(h)|\(name)"] = value
                        lock.unlock()
                    }
                }
            }
        }

        func header(for urlString: String) -> String {
            guard let host = URL(string: urlString)?.host?.lowercased(), !host.isEmpty else { return "" }
            return header(forHost: host)
        }

        func header(forHost host: String) -> String {
            let pre = "\(host.lowercased())|"
            lock.lock()
            let res = map.filter { $0.key.hasPrefix(pre) }
                .map { "\(String($0.key.dropFirst(pre.count)))=\($0.value)" }
                .joined(separator: "; ")
            lock.unlock()
            return res
        }

        func count(forHost host: String) -> Int {
            let pre = "\(host.lowercased())|"
            lock.lock()
            let c = map.keys.filter { $0.hasPrefix(pre) }.count
            lock.unlock()
            return c
        }

        func toJsonString() -> String {
            lock.lock()
            let copy = map
            lock.unlock()
            guard let data = try? JSONSerialization.data(withJSONObject: copy),
                  let s = String(data: data, encoding: .utf8) else { return "{}" }
            return s
        }
    }

    private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        static let shared = NoRedirectDelegate()
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpCookieAcceptPolicy = .never
        cfg.httpShouldSetCookies = false
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 40
        return URLSession(configuration: cfg, delegate: NoRedirectDelegate.shared, delegateQueue: nil)
    }()

    struct HttpResp {
        let code: Int
        let body: String
        let headers: [AnyHashable: Any]
        let finalUrl: String
        let location: String
    }

    private static func headerValue(_ headers: [AnyHashable: Any], _ name: String) -> String? {
        for (k, v) in headers {
            if let ks = k as? String, ks.caseInsensitiveCompare(name) == .orderedSame {
                return v as? String
            }
        }
        return nil
    }

    private static func httpReq(
        url: String,
        method: String = "GET",
        headers: [String: String] = [:],
        body: String? = nil,
        followRedirects: Bool = false,
        stopOnTicket: Bool = false,
        upgradeHttpOnCas: Bool = false,
        externalJar: HostCookieJar? = nil,
        maxHops: Int = 8
    ) async throws -> HttpResp {
        var cur = url
        var curMethod = method
        var curBody = body
        let jar = externalJar ?? HostCookieJar()
        var lastCode = 0
        var lastBody = ""
        var lastHeaders: [AnyHashable: Any] = [:]
        var lastLoc = ""

        for _ in 0..<maxHops {
            guard let parsedUrl = URL(string: cur) else {
                throw BuptClientError.message("无效 URL: \(cur)")
            }
            var req = URLRequest(url: parsedUrl)
            req.httpMethod = curMethod
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
            for (k, v) in headers {
                req.setValue(v, forHTTPHeaderField: k)
            }
            let jarStr = jar.header(for: cur)
            if !jarStr.isEmpty {
                let existing = headers.first(where: { $0.key.caseInsensitiveCompare("Cookie") == .orderedSame })?.value ?? ""
                req.setValue(existing.isEmpty ? jarStr : "\(existing); \(jarStr)", forHTTPHeaderField: "Cookie")
            }
            if let b = curBody {
                req.httpBody = b.data(using: .utf8)
            }

            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                throw BuptClientError.message("非 HTTP 响应")
            }
            lastCode = http.statusCode
            lastHeaders = http.allHeaderFields
            jar.absorb(host: parsedUrl.host ?? "", response: http)
            lastBody = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
            let rawLoc = headerValue(lastHeaders, "Location") ?? ""
            if !rawLoc.isEmpty, let resolved = URL(string: rawLoc, relativeTo: parsedUrl)?.absoluteString {
                lastLoc = resolved
            } else {
                lastLoc = rawLoc
            }

            if followRedirects, [301, 302, 303, 307, 308].contains(lastCode), !lastLoc.isEmpty {
                if stopOnTicket && ticketOf(lastLoc) != nil {
                    break
                }
                var next = lastLoc
                if upgradeHttpOnCas, next.hasPrefix("http://"),
                   next.contains("auth.bupt.edu.cn") || next.contains("ucloud.bupt.edu.cn") {
                    next = "https://" + next.dropFirst(7)
                }
                cur = next
                if lastCode == 303 || ((lastCode == 301 || lastCode == 302) && curMethod == "POST") {
                    curMethod = "GET"
                    curBody = nil
                }
                continue
            }
            break
        }
        return HttpResp(code: lastCode, body: lastBody, headers: lastHeaders, finalUrl: cur, location: lastLoc)
    }

    private static func httpReqBytes(
        url: String,
        headers: [String: String] = [:],
        externalJar: HostCookieJar? = nil,
        maxHops: Int = 6
    ) async throws -> (code: Int, data: Data, contentType: String, finalUrl: String, stoppedOnCas: Bool) {
        var cur = url
        let jar = externalJar ?? HostCookieJar()
        var lastCode = 0
        var lastData = Data()
        var lastCt = ""
        var stoppedOnCas = false

        for _ in 0..<maxHops {
            guard let parsedUrl = URL(string: cur) else { break }
            var req = URLRequest(url: parsedUrl)
            req.httpMethod = "GET"
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
            for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
            let jarStr = jar.header(for: cur)
            if !jarStr.isEmpty { req.setValue(jarStr, forHTTPHeaderField: "Cookie") }

            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { break }
            lastCode = http.statusCode
            jar.absorb(host: parsedUrl.host ?? "", response: http)
            lastCt = headerValue(http.allHeaderFields, "Content-Type") ?? ""
            lastData = data
            let rawLoc = headerValue(http.allHeaderFields, "Location") ?? ""
            if [301, 302, 303, 307, 308].contains(lastCode), !rawLoc.isEmpty,
               let resolved = URL(string: rawLoc, relativeTo: parsedUrl)?.absoluteString {
                if resolved.localizedCaseInsensitiveContains("authserver") || resolved.localizedCaseInsensitiveContains("/cas/") {
                    stoppedOnCas = true
                    break
                }
                cur = resolved
                continue
            }
            break
        }
        return (lastCode, lastData, lastCt, cur, stoppedOnCas)
    }

    // MARK: - Helpers

    private static func formEncode(_ params: [String: String]) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=")
        return params.map { k, v in
            let ek = k.addingPercentEncoding(withAllowedCharacters: allowed) ?? k
            let ev = v.addingPercentEncoding(withAllowedCharacters: allowed) ?? v
            return "\(ek)=\(ev)"
        }.joined(separator: "&")
    }

    private static func urlEncode(_ s: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=/:#?")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func ticketOf(_ urlString: String) -> String? {
        guard !urlString.isEmpty else { return nil }
        return regexFirstGroup(#"[?&]ticket=([^&#]+)"#, in: urlString)
    }

    private static func execOf(_ html: String) -> String {
        if let v = regexFirstGroup(#"name=["']execution["'][^>]*value=["']([^"']+)["']"#, in: html, caseInsensitive: true) {
            return v
        }
        return regexFirstGroup(#"value=["']([^"']+)["'][^>]*name=["']execution["']"#, in: html, caseInsensitive: true) ?? ""
    }

    static func regexFirstGroup(_ pattern: String, in text: String, caseInsensitive: Bool = false) -> String? {
        let opts: NSRegularExpression.Options = caseInsensitive ? [.caseInsensitive] : []
        guard let re = try? NSRegularExpression(pattern: pattern, options: opts) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = re.firstMatch(in: text, range: range), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    static func regexMatches(_ pattern: String, in text: String, caseInsensitive: Bool = false, dotMatchesLineSeparators: Bool = false) -> [NSTextCheckingResult] {
        var opts: NSRegularExpression.Options = []
        if caseInsensitive { opts.insert(.caseInsensitive) }
        if dotMatchesLineSeparators { opts.insert(.dotMatchesLineSeparators) }
        guard let re = try? NSRegularExpression(pattern: pattern, options: opts) else { return [] }
        return re.matches(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text))
    }

    static func htmlUnescape(_ s: String) -> String {
        var out = s
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&mdash;", with: "—")
            .replacingOccurrences(of: "&ndash;", with: "–")
            .replacingOccurrences(of: "&ldquo;", with: "“")
            .replacingOccurrences(of: "&rdquo;", with: "”")
        // Numeric entities &#123;
        if let re = try? NSRegularExpression(pattern: #"&#(\d+);"#) {
            let matches = re.matches(in: out, range: NSRange(out.startIndex..<out.endIndex, in: out)).reversed()
            for m in matches {
                if let rAll = Range(m.range, in: out),
                   let rNum = Range(m.range(at: 1), in: out),
                   let code = UInt32(out[rNum]),
                   let scalar = UnicodeScalar(code) {
                    out.replaceSubrange(rAll, with: String(scalar))
                }
            }
        }
        return out
    }

    static func stripHtml(_ s: String) -> String {
        var t = s
        t = t.replacingOccurrences(of: #"<script[\s\S]*?</script>"#, with: "", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: #"<style[\s\S]*?</style>"#, with: "", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        t = htmlUnescape(t)
        t = t.replacingOccurrences(of: #"[ \t\r\f]+"#, with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func md5Hex(_ s: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(s.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func cleanStr(_ any: Any?, default def: String = "") -> String {
        guard let v = any, !(v is NSNull) else { return def }
        let s = String(describing: v).trimmingCharacters(in: .whitespacesAndNewlines)
        return (s.isEmpty || s == "null") ? def : s
    }

    // MARK: - 1. 节假日

    static func fetchHolidays(year: Int) async throws -> [String: HolidayEntry] {
        let urls = [
            "https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(year).json",
            "https://fastly.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(year).json",
            "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/\(year).json"
        ]
        var lastErr = "无法连接节假日镜像"
        for u in urls {
            do {
                let res = try await httpReq(url: u)
                guard res.code == 200,
                      let data = res.body.data(using: .utf8),
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let days = root["days"] as? [[String: Any]] else {
                    lastErr = "HTTP \(res.code)"
                    continue
                }
                var out: [String: HolidayEntry] = [:]
                for d in days {
                    let date = cleanStr(d["date"])
                    if !date.isEmpty {
                        out[date] = HolidayEntry(
                            off: (d["isOffDay"] as? Bool) ?? false,
                            name: cleanStr(d["name"])
                        )
                    }
                }
                return out
            } catch {
                lastErr = error.localizedDescription
            }
        }
        throw BuptClientError.message(lastErr)
    }

    // MARK: - 2. 云邮 (Ucloud)

    private static func ucHeaders(_ cfg: UcloudConfig, json: Bool = false, withAuth: Bool = true) -> [String: String] {
        var h: [String: String] = [
            "Authorization": ucBasic,
            "Tenant-Id": "000000",
            "Accept": "application/json"
        ]
        if json { h["Content-Type"] = "application/json;charset=UTF-8" }
        if withAuth && !cfg.token.isEmpty { h["Blade-Auth"] = cfg.token }
        let idHdr = cfg.identity.isEmpty ? cfg.roleId : cfg.identity
        if withAuth && !idHdr.isEmpty { h["identity"] = idHdr }
        return h
    }

    private static func ucFetchUserInfoAndRole(_ inCfg: UcloudConfig, trace: inout [String]) async -> UcloudConfig {
        var cfg = inCfg
        do {
            trace.append("④ 读取用户信息 GET /ykt-basics/info")
            let iRes = try await httpReq(url: "\(ucApi)/ykt-basics/info?id=\(urlEncode(cfg.userId))", headers: ucHeaders(cfg))
            if iRes.code == 200,
               let data = iRes.body.data(using: .utf8),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let d = root["data"] as? [String: Any] {
                let ui = d["userInfo"] as? [String: Any]
                let infoId = cleanStr(ui?["id"]).isEmpty ? cleanStr(d["id"]) : cleanStr(ui?["id"])
                if !infoId.isEmpty {
                    cfg.userInfoId = infoId
                    trace.append("   ↳ userInfoId=\(infoId)")
                }
            }
        } catch {
            trace.append("   ! 用户信息跳过（\(error.localizedDescription)）")
        }

        do {
            trace.append("⑤ 读取角色列表 /userroledomaindept/listByUserId")
            let rRes = try await httpReq(url: "\(ucApi)/ykt-basics/userroledomaindept/listByUserId?userId=\(urlEncode(cfg.userId))", headers: ucHeaders(cfg))
            if rRes.code == 200,
               let data = rRes.body.data(using: .utf8),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = root["data"] as? [[String: Any]], !arr.isEmpty {
                var picked = arr[0]
                for o in arr {
                    let alias = cleanStr(o["roleAliase"]).isEmpty ? cleanStr(o["roleCode"]) : cleanStr(o["roleAliase"])
                    let rname = cleanStr(o["roleName"])
                    if alias == "JS005" || rname.contains("学生") {
                        picked = o
                        break
                    }
                }
                let alias = cleanStr(picked["roleAliase"]).isEmpty ? cleanStr(picked["roleCode"]) : cleanStr(picked["roleAliase"])
                let dept = cleanStr(picked["dept"]).isEmpty ? cleanStr(picked["deptId"]) : cleanStr(picked["dept"])
                let rId = cleanStr(picked["id"]).isEmpty ? cleanStr(picked["roleId"]) : cleanStr(picked["id"])
                let rName = cleanStr(picked["roleName"]).isEmpty ? alias : cleanStr(picked["roleName"])
                let identity = (!alias.isEmpty && !dept.isEmpty) ? "\(alias):\(dept)" : (!alias.isEmpty ? alias : rId)
                cfg.roleId = rId
                cfg.roleName = rName
                cfg.identity = identity
                trace.append("   ↳ 选中角色：\(identity) (\(rName))")

                if !rId.isEmpty && !cfg.refreshToken.isEmpty {
                    let roleRes = try await httpReq(
                        url: "\(ucApi)/ykt-basics/oauth/token",
                        method: "POST",
                        headers: [
                            "Authorization": ucBasic,
                            "Tenant-Id": "000000",
                            "Accept": "application/json",
                            "Blade-Auth": cfg.token,
                            "Content-Type": "application/x-www-form-urlencoded"
                        ],
                        body: formEncode([
                            "grant_type": "refresh_token",
                            "refresh_token": cfg.refreshToken,
                            "identity": rId
                        ])
                    )
                    if roleRes.code == 200,
                       let rData = roleRes.body.data(using: .utf8),
                       let rJson = try? JSONSerialization.jsonObject(with: rData) as? [String: Any] {
                        let rTok = cleanStr(rJson["access_token"])
                        if !rTok.isEmpty {
                            cfg.token = rTok
                            let rt = cleanStr(rJson["refresh_token"])
                            if !rt.isEmpty { cfg.refreshToken = rt }
                            let uid = cleanStr(rJson["user_id"])
                            if !uid.isEmpty { cfg.userId = uid }
                            cfg.tokenAt = Int64(Date().timeIntervalSince1970 * 1000)
                            trace.append("   ✓ 已切换为角色令牌")
                        }
                    }
                }
            }
        } catch {
            trace.append("   ! 角色切换失败（继续用登录令牌）：\(error.localizedDescription)")
        }

        if cfg.userInfoId.isEmpty && !cfg.userId.isEmpty {
            if let iRes = try? await httpReq(url: "\(ucApi)/ykt-basics/info?id=\(urlEncode(cfg.userId))", headers: ucHeaders(cfg)),
               iRes.code == 200,
               let data = iRes.body.data(using: .utf8),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let d = root["data"] as? [String: Any] {
                let ui = d["userInfo"] as? [String: Any]
                let infoId = cleanStr(ui?["id"]).isEmpty ? cleanStr(d["id"]) : cleanStr(ui?["id"])
                if !infoId.isEmpty { cfg.userInfoId = infoId }
            }
        }
        return cfg
    }

    static func ucloudLogin(user: String, pwd: String) async throws -> UcloudConfig {
        let u = user.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, !pwd.isEmpty else { throw BuptClientError.message("请填写学号和密码") }
        let casUrl = "\(ucCas)?service=\(urlEncode(ucService))"
        let jar = HostCookieJar()
        var trace: [String] = ["① 打开统一身份认证页"]

        let g1 = try await httpReq(url: casUrl, followRedirects: true, stopOnTicket: true, upgradeHttpOnCas: true, externalJar: jar)
        var ticket = ticketOf(g1.location) ?? ticketOf(g1.finalUrl)
        if ticket == nil {
            if g1.code != 200 {
                throw BuptClientError.message("认证页返回 HTTP \(g1.code)（\(g1.location.isEmpty ? "请检查网络" : g1.location)）")
            }
            let exec = execOf(g1.body)
            if exec.isEmpty {
                if g1.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw BuptClientError.message("认证页返回空（可能被校园网认证拦截）")
                }
                if g1.body.range(of: #"上网认证|校园网|准入|请先登录"#, options: .regularExpression) != nil {
                    throw BuptClientError.message("连到了校园网准入网关，请先联网后再试")
                }
                throw BuptClientError.message("认证页未找到 execution（长度 \(g1.body.count) 字节）")
            }
            trace.append("   ↳ 获取到 execution（\(exec.count) 字符）")

            let postTarget = g1.finalUrl.isEmpty ? casUrl : g1.finalUrl
            trace.append("② 提交学工号与密码")
            let p1 = try await httpReq(
                url: postTarget,
                method: "POST",
                headers: [
                    "Content-Type": "application/x-www-form-urlencoded",
                    "Referer": postTarget
                ],
                body: formEncode([
                    "username": u,
                    "password": pwd,
                    "type": "username_password",
                    "execution": exec,
                    "_eventId": "submit"
                ]),
                followRedirects: false,
                externalJar: jar
            )
            ticket = ticketOf(p1.location) ?? ticketOf(p1.finalUrl)
            if ticket == nil, [301, 302, 303, 307, 308].contains(p1.code), !p1.location.isEmpty {
                let pFollow = try await httpReq(url: p1.location, followRedirects: true, stopOnTicket: true, upgradeHttpOnCas: true, externalJar: jar, maxHops: 5)
                ticket = ticketOf(pFollow.location) ?? ticketOf(pFollow.finalUrl)
            }
            if ticket == nil {
                let plain = stripHtml(p1.body)
                if plain.range(of: #"用户名或密码错误|账号或密码错误|密码错误|用户名不存在|账号不存在"#, options: .regularExpression) != nil {
                    throw BuptClientError.message("统一身份认证未通过（学号或密码错误）")
                }
                if p1.body.range(of: #"name\s*=\s*["']?captcha\b"#, options: [.regularExpression, .caseInsensitive]) != nil ||
                    plain.range(of: #"请输入验证码|验证码不正确|验证码错误"#, options: .regularExpression) != nil {
                    throw BuptClientError.message("CAS 要求输入验证码，请先用手机浏览器登录一次云邮后再试")
                }
                if p1.code == 423 { throw BuptClientError.message("认证服务返回 423（临时锁定，请稍后再试）") }
                if p1.code == 401 || p1.code == 200 { throw BuptClientError.message("统一身份认证未通过（学号或密码不对，HTTP \(p1.code)）") }
                throw BuptClientError.message("认证未返回 ticket（HTTP \(p1.code)）")
            }
        }

        trace.append("③ 换取云邮 OAuth2 令牌")
        let tRes = try await httpReq(
            url: "\(ucApi)/ykt-basics/oauth/token",
            method: "POST",
            headers: [
                "Authorization": ucBasic,
                "Tenant-Id": "000000",
                "Accept": "application/json",
                "Content-Type": "application/x-www-form-urlencoded"
            ],
            body: formEncode(["ticket": ticket!, "grant_type": "third"])
        )
        guard tRes.code == 200 else {
            throw BuptClientError.message("换取令牌失败：HTTP \(tRes.code) \(String(tRes.body.prefix(100)))")
        }
        guard let tData = tRes.body.data(using: .utf8),
              let tJson = try? JSONSerialization.jsonObject(with: tData) as? [String: Any] else {
            throw BuptClientError.message("令牌响应解析失败")
        }
        let token = cleanStr(tJson["access_token"])
        guard !token.isEmpty else {
            throw BuptClientError.message(cleanStr(tJson["error_description"], default: "未返回 access_token"))
        }

        var baseCfg = UcloudConfig(
            on: true,
            id: u,
            pwd: pwd,
            token: token,
            refreshToken: cleanStr(tJson["refresh_token"]),
            userId: cleanStr(tJson["user_id"]),
            tokenAt: Int64(Date().timeIntervalSince1970 * 1000),
            trace: trace
        )
        baseCfg = await ucFetchUserInfoAndRole(baseCfg, trace: &trace)
        baseCfg.trace = Array(trace.suffix(30))
        return baseCfg
    }

    static func ensureUcloudToken(_ inCfg: UcloudConfig) async throws -> UcloudConfig {
        var cfg = inCfg
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let fresh = !cfg.token.isEmpty && (nowMs - cfg.tokenAt) < 25 * 60 * 1000
        if !fresh {
            var refreshed = false
            if !cfg.refreshToken.isEmpty {
                var params: [String: String] = [
                    "grant_type": "refresh_token",
                    "refresh_token": cfg.refreshToken
                ]
                if !cfg.roleId.isEmpty { params["identity"] = cfg.roleId }
                if let r = try? await httpReq(
                    url: "\(ucApi)/ykt-basics/oauth/token",
                    method: "POST",
                    headers: [
                        "Authorization": ucBasic,
                        "Tenant-Id": "000000",
                        "Accept": "application/json",
                        "Content-Type": "application/x-www-form-urlencoded"
                    ],
                    body: formEncode(params)
                ), r.code == 200,
                   let data = r.body.data(using: .utf8),
                   let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let tok = cleanStr(o["access_token"])
                    if !tok.isEmpty {
                        cfg.token = tok
                        let rt = cleanStr(o["refresh_token"])
                        if !rt.isEmpty { cfg.refreshToken = rt }
                        let uid = cleanStr(o["user_id"])
                        if !uid.isEmpty { cfg.userId = uid }
                        cfg.tokenAt = nowMs
                        refreshed = true
                    }
                }
            }
            if !refreshed {
                return try await ucloudLogin(user: cfg.id, pwd: cfg.pwd)
            }
        }
        if !cfg.userId.isEmpty && (cfg.identity.isEmpty || cfg.roleId.isEmpty || cfg.userInfoId.isEmpty) {
            var tr = cfg.trace
            cfg = await ucFetchUserInfoAndRole(cfg, trace: &tr)
            cfg.trace = Array(tr.suffix(30))
        }
        return cfg
    }

    static func syncUcloudTodos(_ inCfg: UcloudConfig) async throws -> (UcloudConfig, [UcloudTodoItem]) {
        var cfg = try await ensureUcloudToken(inCfg)
        var uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)
        var r = try await httpReq(url: "\(ucApi)/ykt-site/site/student/undone?userId=\(urlEncode(uid))", headers: ucHeaders(cfg))
        if r.code == 401 || r.code == 403 {
            cfg = try await ucloudLogin(user: cfg.id, pwd: cfg.pwd)
            uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)
            r = try await httpReq(url: "\(ucApi)/ykt-site/site/student/undone?userId=\(urlEncode(uid))", headers: ucHeaders(cfg))
        }
        guard r.code == 200 else { throw BuptClientError.message("拉取云邮待办失败：HTTP \(r.code)") }

        guard let data = r.body.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataObj = root["data"] as? [String: Any] else {
            return (cfg, [])
        }
        let list = dataObj["undoneList"] as? [[String: Any]] ?? []
        var courseMap = cfg.courseMap
        var itemsRaw: [UcloudTodoItem] = []

        for o in list {
            let id = [cleanStr(o["activityId"]), cleanStr(o["undoneId"]), cleanStr(o["id"])].first { !$0.isEmpty } ?? ""
            let ownSite = [cleanStr(o["siteName"]), cleanStr(o["site"])].first { !$0.isEmpty } ?? ""
            let endT = [cleanStr(o["endTime"]), cleanStr(o["endtime"]), cleanStr(o["deadline"])].first { !$0.isEmpty } ?? ""
            let title = [cleanStr(o["activityName"]), cleanStr(o["undoneName"]), cleanStr(o["name"], default: "未命名作业")].first { !$0.isEmpty } ?? "未命名作业"
            itemsRaw.append(UcloudTodoItem(
                id: id,
                title: title,
                endTime: endT,
                siteName: ownSite,
                type: (o["type"] as? Int) ?? 3,
                activityType: cleanStr(o["assignmentType"])
            ))
        }

        var needIds = Set(itemsRaw.filter { !$0.id.isEmpty && $0.siteName.isEmpty && courseMap[$0.id] == nil }.map { $0.id })
        if !needIds.isEmpty {
            if let cRes = try? await httpReq(
                url: "\(ucApi)/ykt-site/site/list/student/current?size=999999&current=1&userId=\(urlEncode(uid))&siteRoleCode=2",
                headers: ucHeaders(cfg)
            ), cRes.code == 200,
               let cData = cRes.body.data(using: .utf8),
               let cRoot = try? JSONSerialization.jsonObject(with: cData) as? [String: Any],
               let cObj = cRoot["data"] as? [String: Any],
               let records = cObj["records"] as? [[String: Any]] {
                for course in records {
                    if needIds.isEmpty { break }
                    let sid = cleanStr(course["id"])
                    let sname = cleanStr(course["siteName"])
                    if sid.isEmpty || sname.isEmpty { continue }
                    let payload: [String: Any] = [
                        "userId": uid,
                        "siteId": sid,
                        "keyword": "",
                        "current": 1,
                        "size": 200,
                        "studentAssignmentStatus": NSNull(),
                        "status": 0
                    ]
                    guard let bodyData = try? JSONSerialization.data(withJSONObject: payload),
                          let bodyStr = String(data: bodyData, encoding: .utf8),
                          let wRes = try? await httpReq(url: "\(ucApi)/ykt-site/work/student/list", method: "POST", headers: ucHeaders(cfg, json: true), body: bodyStr),
                          wRes.code == 200,
                          let wData = wRes.body.data(using: .utf8),
                          let wRoot = try? JSONSerialization.jsonObject(with: wData) as? [String: Any],
                          let wObj = wRoot["data"] as? [String: Any],
                          let wRecs = wObj["records"] as? [[String: Any]] else { continue }
                    for w in wRecs {
                        let wid = cleanStr(w["id"]).isEmpty ? cleanStr(w["assignmentId"]) : cleanStr(w["id"])
                        if !wid.isEmpty && needIds.contains(wid) {
                            courseMap[wid] = sname
                            needIds.remove(wid)
                        }
                    }
                }
            }
        }

        let items = itemsRaw.map { it -> UcloudTodoItem in
            var copy = it
            if copy.siteName.isEmpty, let resolved = courseMap[copy.id] { copy.siteName = resolved }
            return copy
        }
        var seen = Set(cfg.seen)
        items.forEach { if !$0.id.isEmpty { seen.insert($0.id) } }
        cfg.lastSync = Int64(Date().timeIntervalSince1970 * 1000)
        cfg.lastError = ""
        cfg.courseMap = courseMap
        cfg.seen = Array(seen)
        cfg.seenInit = true
        cfg.items = items
        return (cfg, items)
    }

    static func fetchUcloudTodoDetail(_ inCfg: UcloudConfig, activityId: String) async throws -> (UcloudConfig, UcloudDetailCache) {
        let cfg = try await ensureUcloudToken(inCfg)
        let r = try await httpReq(url: "\(ucApi)/ykt-site/work/detail?assignmentId=\(urlEncode(activityId))", headers: ucHeaders(cfg))
        guard r.code == 200 else { throw BuptClientError.message("HTTP \(r.code)") }
        let data = r.body.data(using: .utf8) ?? Data()
        let root = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let d = (root["data"] as? [String: Any]) ?? [:]
        let cache = UcloudDetailCache(
            content: String(stripHtml(cleanStr(d["assignmentContent"])).prefix(4000)),
            fullMark: (d["fullMark"] as? Double) ?? 0.0,
            chapter: cleanStr(d["chapterName"]),
            attachments: (d["assignmentResource"] as? [Any])?.count ?? 0,
            beginTime: cleanStr(d["assignmentBeginTime"]),
            endTime: cleanStr(d["assignmentEndTime"]),
            fetchedAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        return (cfg, cache)
    }

    // MARK: - 2b. 二维码签到

    struct QrSignAttempt: Sendable {
        let bodyJson: String
        let status: Int
        let code: String
        let msg: String
        let rawResp: String
    }

    struct QrSignResult: Sendable {
        let ok: Bool
        let qrText: String
        let summaryMsg: String
        let okBody: String
        let okResp: String
        let tried: [QrSignAttempt]
        let updatedCfg: UcloudConfig?
    }

    private static func ucSignCheckedBody(raw: String, userId: String) -> [String: Any]? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.localizedCaseInsensitiveContains("checkwork"),
              let bar = s.firstIndex(of: "|") else { return nil }
        let seg = String(s[s.index(after: bar)...])
        guard !seg.isEmpty else { return nil }
        var q: [String: String] = [:]
        for pair in seg.split(separator: "&") {
            guard let eq = pair.firstIndex(of: "=") else { continue }
            let k = String(pair[..<eq]).removingPercentEncoding ?? String(pair[..<eq])
            let v = String(pair[pair.index(after: eq)...]).removingPercentEncoding ?? String(pair[pair.index(after: eq)...])
            q[k] = v
        }
        let aid = [q["id"], q["attendanceId"], q["attendanceDetailId"]].compactMap { $0 }.first { !$0.isEmpty }
        guard let aid else { return nil }
        var info: [String: Any] = [
            "attendanceId": aid,
            "siteId": q["siteId"] ?? "",
            "userId": userId
        ]
        if let lessonId = q["classLessonId"], !lessonId.isEmpty { info["classLessonId"] = lessonId }
        var body: [String: Any] = ["attendanceDetailInfo": info]
        if let ct = q["createTime"], !ct.isEmpty { body["qrCodeCreateTime"] = ct }
        return body
    }

    private static func ucSignCandidates(rawQr: String, userId: String) -> [[String: Any]] {
        let raw = rawQr.trimmingCharacters(in: .whitespacesAndNewlines)
        if let checked = ucSignCheckedBody(raw: raw, userId: userId) { return [checked] }
        var out: [[String: Any]] = []
        var seen = Set<String>()
        func push(_ o: [String: Any]) {
            guard !o.isEmpty,
                  let d = try? JSONSerialization.data(withJSONObject: o, options: .sortedKeys),
                  let k = String(data: d, encoding: .utf8),
                  seen.insert(k).inserted else { return }
            out.append(o)
        }
        if let u = URL(string: raw) {
            var q: [String: Any] = [:]
            if let query = u.query, !query.isEmpty {
                for pair in query.split(separator: "&") {
                    guard let eq = pair.firstIndex(of: "=") else { continue }
                    let k = String(pair[..<eq]).removingPercentEncoding ?? String(pair[..<eq])
                    let v = String(pair[pair.index(after: eq)...]).removingPercentEncoding ?? String(pair[pair.index(after: eq)...])
                    q[k] = v
                }
                if !q.isEmpty {
                    push(q)
                    var withUrl = q
                    withUrl["url"] = raw
                    push(withUrl)
                }
            }
            let last = u.pathComponents.last(where: { $0 != "/" && !$0.isEmpty }) ?? ""
            if !last.isEmpty && q["code"] == nil && q["signCode"] == nil {
                push(["code": last])
            }
        }
        if raw.hasPrefix("{"),
           let d = raw.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            push(obj)
        }
        for k in ["code", "signCode", "qrCode", "signNum", "content", "sign", "no"] {
            push([k: raw])
        }
        push(["data": raw])
        return out
    }

    static func submitQrSignDetailed(_ inCfg: UcloudConfig, rawQr: String) async throws -> QrSignResult {
        let trimmed = rawQr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return QrSignResult(ok: false, qrText: trimmed, summaryMsg: "二维码内容为空", okBody: "", okResp: "", tried: [], updatedCfg: nil)
        }
        var cfg = try await ensureUcloudToken(inCfg)
        if cfg.userId.isEmpty { cfg = try await ucloudLogin(user: cfg.id, pwd: cfg.pwd) }
        guard !cfg.token.isEmpty, !cfg.userId.isEmpty else {
            return QrSignResult(ok: false, qrText: trimmed, summaryMsg: "云邮用户信息缺失，请先在设置中登录云邮", okBody: "", okResp: "", tried: [], updatedCfg: nil)
        }

        let cands = ucSignCandidates(rawQr: trimmed, userId: cfg.userId)
        var tried: [QrSignAttempt] = []
        var retriedLogin = false

        for body in cands {
            let bodyData = (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
            var bodyStr = String(data: bodyData, encoding: .utf8) ?? "{}"
            var r = try await httpReq(url: "\(ucApi)/ykt-site/attendancedetailinfo/sign", method: "POST", headers: ucHeaders(cfg, json: true), body: bodyStr)
            if (r.code == 401 || r.code == 403) && !retriedLogin {
                retriedLogin = true
                cfg = try await ucloudLogin(user: cfg.id, pwd: cfg.pwd)
                let updated = ucSignCheckedBody(raw: trimmed, userId: cfg.userId) ?? body
                let uData = (try? JSONSerialization.data(withJSONObject: updated)) ?? Data()
                bodyStr = String(data: uData, encoding: .utf8) ?? "{}"
                r = try await httpReq(url: "\(ucApi)/ykt-site/attendancedetailinfo/sign", method: "POST", headers: ucHeaders(cfg, json: true), body: bodyStr)
            }
            let respJson = (r.body.data(using: .utf8)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let codeInt = (respJson?["code"] as? Int) ?? -1
            let codeStr = cleanStr(respJson?["code"])
            let isOk = r.code == 200 && respJson != nil && (
                (respJson?["success"] as? Bool) == true ||
                codeInt == 200 || codeInt == 0 || codeStr == "200"
            )
            let msg = [cleanStr(respJson?["msg"]), cleanStr(respJson?["message"])].first { !$0.isEmpty } ?? "HTTP \(r.code): \(String(r.body.prefix(150)))"
            if isOk {
                return QrSignResult(
                    ok: true,
                    qrText: trimmed,
                    summaryMsg: "签到成功：\(msg)",
                    okBody: bodyStr,
                    okResp: String(r.body.prefix(400)),
                    tried: tried,
                    updatedCfg: cfg
                )
            }
            tried.append(QrSignAttempt(bodyJson: bodyStr, status: r.code, code: codeStr, msg: msg, rawResp: String(r.body.prefix(300))))
        }
        let lastMsg = tried.last?.msg.isEmpty == false ? tried.last!.msg : "签到未成功"
        return QrSignResult(ok: false, qrText: trimmed, summaryMsg: lastMsg, okBody: "", okResp: "", tried: tried, updatedCfg: cfg)
    }

    static func submitQrSign(_ inCfg: UcloudConfig, rawQr: String) async throws -> (UcloudConfig, String) {
        let res = try await submitQrSignDetailed(inCfg, rawQr: rawQr)
        let cfg = res.updatedCfg ?? inCfg
        if !res.ok { throw BuptClientError.message(res.summaryMsg) }
        return (cfg, res.summaryMsg)
    }

    // MARK: - 3. 作业档案

    static func fetchHwPreviewUrl(_ inCfg: UcloudConfig, resourceId: String, fileName: String) async throws -> (UcloudConfig, String) {
        let cfg = try await ensureUcloudToken(inCfg)
        let r = try await httpReq(url: "\(ucApi)/blade-source/resource/preview-url?resourceId=\(urlEncode(resourceId))", headers: ucHeaders(cfg))
        guard r.code == 200 else { throw BuptClientError.message("预览地址请求失败 HTTP \(r.code)") }
        let root = (r.body.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) ?? [:]
        let raw = root["data"]
        var pv = ""
        var viewer = ""
        if let s = raw as? String { pv = s }
        else if let o = raw as? [String: Any] {
            pv = cleanStr(o["previewUrl"])
            viewer = cleanStr(o["onlinePreview"])
        }
        let ext = fileName.split(separator: ".").last.map { String($0).lowercased() } ?? ""
        let url: String
        if pv.isEmpty { url = "" }
        else if ext == "mp4" { url = "https://ucloud.bupt.edu.cn/uclass/yunfile.html#/viewVideo?url=\(urlEncode(pv))" }
        else if ext == "mp3" || ext == "m4a" { url = "https://ucloud.bupt.edu.cn/uclass/yunfile.html#/viewAudio?url=\(urlEncode(pv))" }
        else if !viewer.isEmpty { url = viewer + urlEncode(pv) }
        else { url = pv }
        if url.isEmpty { throw BuptClientError.message("该附件暂无在线预览地址") }
        return (cfg, url)
    }

    static func fetchHwExcellentDetail(_ inCfg: UcloudConfig, assignmentId: String, ex: HwExcellentItem) async throws -> (UcloudConfig, HwExcellentItem) {
        let cfg = try await ensureUcloudToken(inCfg)
        var payload: [String: Any] = [:]
        if !ex.audiencesId.isEmpty { payload["audiencesId"] = ex.audiencesId }
        else {
            payload["assignmentId"] = assignmentId
            payload["teamId"] = ex.teamId
        }
        let bData = (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
        let bStr = String(data: bData, encoding: .utf8) ?? "{}"
        let r = try await httpReq(url: "\(ucApi)/ykt-site/work/excellenceDetail", method: "POST", headers: ucHeaders(cfg, json: true), body: bStr)
        guard r.code == 200 else { throw BuptClientError.message("获取优秀作业详情失败 HTTP \(r.code)") }
        let root = (r.body.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) ?? [:]
        let d = (root["data"] as? [String: Any]) ?? [:]
        let fa = (d["fileList"] as? [[String: Any]]) ?? []
        let files = fa.map { f in
            HwAttachment(resourceId: cleanStr(f["resourceId"]), name: cleanStr(f["resourceName"], default: "附件"), ext: cleanStr(f["resourceType"]))
        }
        var copy = ex
        copy.content = String(stripHtml(cleanStr(d["assignmentContent"])).prefix(4000))
        copy.comment = stripHtml(cleanStr(d["assignmentComment"]))
        copy.files = files
        return (cfg, copy)
    }

    static func fetchHwTermsAndCourses(_ inCfg: UcloudConfig) async throws -> (UcloudConfig, [HwTerm], [HwCourse]) {
        var cfg = try await ensureUcloudToken(inCfg)
        var uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)

        var tRes = try await httpReq(url: "\(ucApi)/ykt-site/base-term/list?size=9999", headers: ucHeaders(cfg))
        if tRes.code == 401 || tRes.code == 403 {
            cfg = try await ucloudLogin(user: cfg.id, pwd: cfg.pwd)
            uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)
            tRes = try await httpReq(url: "\(ucApi)/ykt-site/base-term/list?size=9999", headers: ucHeaders(cfg))
        }
        if tRes.code != 200 {
            if let fb = try? await httpReq(url: "\(ucApi)/ykt-basics/base-term/list?size=9999&current=1", headers: ucHeaders(cfg)), fb.code == 200 {
                tRes = fb
            }
        }
        guard tRes.code == 200 else { throw BuptClientError.message("拉取学期列表失败：HTTP \(tRes.code)") }

        var allTerms: [HwTerm] = []
        if let tData = tRes.body.data(using: .utf8),
           let tRoot = try? JSONSerialization.jsonObject(with: tData) as? [String: Any] {
            let recs = (tRoot["data"] as? [String: Any])?["records"] as? [[String: Any]]
                ?? (tRoot["data"] as? [[String: Any]]) ?? []
            for t in recs {
                let tid = cleanStr(t["id"])
                if tid.isEmpty { continue }
                let isCur = (t["isCurrent"] as? Int) == 1 || (t["isCurrent"] as? Bool) == true
                allTerms.append(HwTerm(id: tid, name: cleanStr(t["termName"]).isEmpty ? cleanStr(t["name"], default: "学期") : cleanStr(t["termName"]), isCurrent: isCur))
            }
        }

        var courses: [HwCourse] = []
        var seenSite = Set<String>()
        var cRes = try await httpReq(url: "\(ucApi)/ykt-site/site/list/student/current?size=99999&current=1&userId=\(urlEncode(uid))&siteRoleCode=2", headers: ucHeaders(cfg))
        if cRes.code == 401 || cRes.code == 403 {
            cfg = try await ucloudLogin(user: cfg.id, pwd: cfg.pwd)
            uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)
            cRes = try await httpReq(url: "\(ucApi)/ykt-site/site/list/student/current?size=99999&current=1&userId=\(urlEncode(uid))&siteRoleCode=2", headers: ucHeaders(cfg))
        }
        guard cRes.code == 200 else { throw BuptClientError.message("拉取课程列表失败：HTTP \(cRes.code)") }

        func absorb(_ body: String) {
            guard let d = body.data(using: .utf8),
                  let root = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let obj = root["data"] as? [String: Any],
                  let recs = obj["records"] as? [[String: Any]] else { return }
            for c in recs {
                let sid = cleanStr(c["id"])
                if !sid.isEmpty && seenSite.insert(sid).inserted {
                    courses.append(HwCourse(
                        siteId: sid,
                        termId: cleanStr(c["termId"]),
                        name: cleanStr(c["siteName"]),
                        teacher: cleanStr(c["teacherName"]),
                        termName: cleanStr(c["termName"])
                    ))
                }
            }
        }
        absorb(cRes.body)
        if let hRes = try? await httpReq(url: "\(ucApi)/ykt-site/site/list/student/history?size=99999&current=1&userId=\(urlEncode(uid))&siteRoleCode=2", headers: ucHeaders(cfg)), hRes.code == 200 {
            absorb(hRes.body)
        }

        let termById = Dictionary(uniqueKeysWithValues: allTerms.map { ($0.id, $0) })
        let orderById = Dictionary(uniqueKeysWithValues: allTerms.enumerated().map { ($0.element.id, $0.offset) })
        var courseTerms: [HwTerm] = []
        var seenTerms = Set<String>()
        for c in courses where !c.termId.isEmpty && seenTerms.insert(c.termId).inserted {
            courseTerms.append(termById[c.termId] ?? HwTerm(id: c.termId, name: c.termName.isEmpty ? "学期 \(c.termId)" : c.termName, isCurrent: false))
        }
        let filteredTerms: [HwTerm]
        if !courseTerms.isEmpty {
            filteredTerms = courseTerms.sorted { (orderById[$0.id] ?? 999) < (orderById[$1.id] ?? 999) }
        } else if let fb = allTerms.first(where: { $0.isCurrent }) ?? allTerms.first {
            filteredTerms = [fb]
        } else {
            filteredTerms = []
        }
        return (cfg, filteredTerms, courses)
    }

    private static func hwFmtTimestamp(_ ms: Int64) -> String {
        guard ms > 0 else { return "" }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: Date(timeIntervalSince1970: Double(ms) / 1000.0))
    }

    private static func hwPickGradeTime(_ d: [String: Any]) -> String {
        let keys = ["correctTime", "correctAt", "gradeTime", "gradedAt", "remarkTime", "remarkAt", "reviewTime", "markTime", "checkTime", "assignmentCorrectTime", "assignmentUpdateTime", "correctDate", "updateTime", "modifyTime"]
        for k in keys {
            let raw = cleanStr(d[k])
            if raw.isEmpty { continue }
            if let m = regexMatches(#"^(\d{4})-(\d{1,2})-(\d{1,2})[T\s](\d{1,2}:\d{2})"#, in: raw).first,
               m.numberOfRanges >= 5,
               let r1 = Range(m.range(at: 1), in: raw),
               let r2 = Range(m.range(at: 2), in: raw),
               let r3 = Range(m.range(at: 3), in: raw),
               let r4 = Range(m.range(at: 4), in: raw) {
                let p2 = raw[r2].count == 1 ? "0\(raw[r2])" : String(raw[r2])
                let p3 = raw[r3].count == 1 ? "0\(raw[r3])" : String(raw[r3])
                return "\(raw[r1])-\(p2)-\(p3) \(raw[r4])"
            }
            return String(raw.prefix(16))
        }
        return ""
    }

    static func fetchHwTermItems(_ inCfg: UcloudConfig, courses: [HwCourse], gradedSeen: inout [String: Int64]) async throws -> (UcloudConfig, [HwSubmissionItem]) {
        var cfg = try await ensureUcloudToken(inCfg)
        var uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)

        struct RawEntry {
            let aid: String
            let siteId: String
            let courseName: String
            let title: String
            let chapterName: String
            let submitTime: String
            let endTime: String
            let isOverTime: Bool
            let initStatus: Int
        }

        var collected: [RawEntry] = []
        var seenIds = Set<String>()
        var retriedAuth = false

        for course in courses {
            let payload: [String: Any] = [
                "siteId": course.siteId,
                "userId": uid,
                "keyword": "",
                "chapterId": "",
                "nodeId": "",
                "current": 1,
                "size": 500,
                "studentAssignmentStatus": NSNull(),
                "status": 0,
                "sortType": NSNull()
            ]
            guard let bData = try? JSONSerialization.data(withJSONObject: payload),
                  let bStr = String(data: bData, encoding: .utf8) else { continue }
            var r = try await httpReq(url: "\(ucApi)/ykt-site/work/student/list", method: "POST", headers: ucHeaders(cfg, json: true), body: bStr)
            if (r.code == 401 || r.code == 403) && !retriedAuth {
                retriedAuth = true
                cfg = try await ucloudLogin(user: cfg.id, pwd: cfg.pwd)
                uid = !cfg.userInfoId.isEmpty ? cfg.userInfoId : (!cfg.userId.isEmpty ? cfg.userId : cfg.id)
                r = try await httpReq(url: "\(ucApi)/ykt-site/work/student/list", method: "POST", headers: ucHeaders(cfg, json: true), body: bStr)
            }
            guard r.code == 200,
                  let rd = r.body.data(using: .utf8),
                  let root = try? JSONSerialization.jsonObject(with: rd) as? [String: Any],
                  let obj = root["data"] as? [String: Any],
                  let recs = obj["records"] as? [[String: Any]] else { continue }
            for o in recs {
                let aid = cleanStr(o["id"]).isEmpty ? cleanStr(o["assignmentId"]) : cleanStr(o["id"])
                let submitTime = cleanStr(o["submitTime"])
                if aid.isEmpty || submitTime.isEmpty || !seenIds.insert(aid).inserted { continue }
                let over = (o["isOverTime"] as? Int) == 1 || (o["isOverTime"] as? Bool) == true
                collected.append(RawEntry(
                    aid: aid,
                    siteId: course.siteId,
                    courseName: course.name,
                    title: cleanStr(o["assignmentTitle"]),
                    chapterName: cleanStr(o["chapterName"]),
                    submitTime: submitTime,
                    endTime: cleanStr(o["assignmentEndTime"]),
                    isOverTime: over,
                    initStatus: (o["assignmentStatus"] as? Int) ?? 0
                ))
            }
        }

        // Dedup by courseName + title keeping latest submitTime
        var dedup: [(RawEntry, Int)] = []
        var keyIdx: [String: Int] = [:]
        for entry in collected.sorted(by: { $0.submitTime > $1.submitTime }) {
            let k = "\(entry.courseName)\u{0001}\(entry.title)"
            if let idx = keyIdx[k] {
                dedup[idx].1 += 1
            } else {
                keyIdx[k] = dedup.count
                dedup.append((entry, 1))
            }
        }
        if dedup.isEmpty { return (cfg, []) }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        var results: [HwSubmissionItem] = []

        // Bounded concurrency (4 at a time)
        let batchSize = 4
        for start in stride(from: 0, to: dedup.count, by: batchSize) {
            let slice = Array(dedup[start..<min(start + batchSize, dedup.count)])
            let batch = await withTaskGroup(of: HwSubmissionItem.self) { group in
                for (entry, dupCount) in slice {
                    group.addTask {
                        var subFiles: [HwAttachment] = []
                        var topicFiles: [HwAttachment] = []
                        var comment = ""
                        var score = ""
                        var fullMark = ""
                        var content = ""
                        var gradeTime = ""
                        var status = entry.initStatus

                        if let dRes = try? await httpReq(url: "\(ucApi)/ykt-site/work/detail?assignmentId=\(urlEncode(entry.aid))", headers: ucHeaders(cfg)),
                           dRes.code == 200,
                           let dData = dRes.body.data(using: .utf8),
                           let dRoot = try? JSONSerialization.jsonObject(with: dData) as? [String: Any],
                           let d = dRoot["data"] as? [String: Any] {
                            let st = (d["assignmentStatus"] as? Int) ?? status
                            status = st
                            if let sNum = d["assignmentScore"] as? Double, sNum >= 0 {
                                score = sNum.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(sNum)) : String(format: "%.1f", sNum)
                            } else {
                                score = cleanStr(d["assignmentScore"])
                            }
                            if let fNum = d["fullMark"] as? Double, fNum > 0 {
                                fullMark = fNum.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(fNum)) : String(format: "%.1f", fNum)
                            }
                            comment = stripHtml(cleanStr(d["assignmentComment"]))
                            content = String(stripHtml(cleanStr(d["assignmentContent"])).prefix(3000))
                            gradeTime = hwPickGradeTime(d)

                            if let sfa = d["submitFileList"] as? [[String: Any]] {
                                for f in sfa {
                                    subFiles.append(HwAttachment(resourceId: cleanStr(f["resourceId"]), name: cleanStr(f["resourceName"], default: "附件"), ext: cleanStr(f["resourceType"])))
                                }
                            }
                            if let ar = d["assignmentResource"] as? [[String: Any]] {
                                for f in ar {
                                    topicFiles.append(HwAttachment(resourceId: cleanStr(f["resourceId"]), name: cleanStr(f["resourceName"], default: "附件"), ext: cleanStr(f["resourceType"])))
                                }
                            }
                        }

                        var exList: [HwExcellentItem] = []
                        if let eRes = try? await httpReq(url: "\(ucApi)/ykt-site/work/excellenceList?assignmentId=\(urlEncode(entry.aid))", headers: ucHeaders(cfg)),
                           eRes.code == 200,
                           let eData = eRes.body.data(using: .utf8),
                           let eRoot = try? JSONSerialization.jsonObject(with: eData) as? [String: Any],
                           let eArr = eRoot["data"] as? [[String: Any]] {
                            for e in eArr {
                                exList.append(HwExcellentItem(
                                    audiencesId: cleanStr(e["audiencesId"]),
                                    teamId: cleanStr(e["teamId"]),
                                    userId: cleanStr(e["userId"]),
                                    account: cleanStr(e["account"]),
                                    realName: cleanStr(e["studentName"], default: cleanStr(e["realName"], default: "同学")),
                                    className: cleanStr(e["className"]),
                                    score: cleanStr(e["assignmentScore"]),
                                    submitTime: cleanStr(e["submitTime"])
                                ))
                            }
                        }

                        return HwSubmissionItem(
                            id: entry.aid,
                            siteId: entry.siteId,
                            courseName: entry.courseName,
                            title: entry.title,
                            chapterName: entry.chapterName,
                            submitTime: entry.submitTime,
                            gradeTime: gradeTime,
                            endTime: entry.endTime,
                            isOverTime: entry.isOverTime,
                            status: status,
                            score: score,
                            comment: comment,
                            myContent: content,
                            myFiles: subFiles,
                            excellent: exList,
                            mergedCount: dupCount
                        )
                    }
                }
                var out: [HwSubmissionItem] = []
                for await item in group { out.append(item) }
                return out
            }
            results.append(contentsOf: batch)
        }

        // Update gradedSeen for newly graded items
        for idx in results.indices {
            if results[idx].status == 2 || !results[idx].score.isEmpty {
                if results[idx].gradeTime.isEmpty {
                    let ts = gradedSeen[results[idx].id] ?? nowMs
                    gradedSeen[results[idx].id] = ts
                    results[idx].gradeTime = hwFmtTimestamp(ts)
                }
            }
        }
        results.sort { $0.submitTime > $1.submitTime }
        return (cfg, results)
    }

    // MARK: - 4. 信息门户 (Portal)

    private static func isPortalLoginPage(_ html: String) -> Bool {
        if html.contains("退出") && html.contains("门户首页") { return false }
        return html.range(of: #"authserver|统一身份认证|系统发生错误|错误标识码"#, options: .regularExpression) != nil
    }

    private static func portalLoginJar(user: String, pwd: String) async throws -> HostCookieJar {
        let u = user.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, !pwd.isEmpty else { throw BuptClientError.message("请先在设置中填写信息门户账号与密码") }
        let casUrl = "\(ucCas)?service=\(urlEncode(ptBase))"
        let jar = HostCookieJar()

        let r = try await httpReq(url: casUrl, followRedirects: true, stopOnTicket: true, upgradeHttpOnCas: true, externalJar: jar, maxHops: 5)
        var ticket = ticketOf(r.location) ?? ticketOf(r.finalUrl)
        if ticket == nil {
            let exec = execOf(r.body)
            if exec.isEmpty {
                if r.body.isEmpty { throw BuptClientError.message("门户认证页返回空（HTTP \(r.code)，请检查网络或校园网连接）") }
                if r.body.range(of: #"上网认证|校园网|准入|请先登录"#, options: .regularExpression) != nil {
                    throw BuptClientError.message("连到了校园网准入网关，请先联网后再试")
                }
                throw BuptClientError.message("门户认证页未找到 execution（HTTP \(r.code)）")
            }
            let postTarget = r.finalUrl.isEmpty ? casUrl : r.finalUrl
            let p = try await httpReq(
                url: postTarget,
                method: "POST",
                headers: ["Content-Type": "application/x-www-form-urlencoded", "Referer": postTarget],
                body: formEncode(["username": u, "password": pwd, "type": "username_password", "execution": exec, "_eventId": "submit"]),
                followRedirects: false,
                externalJar: jar
            )
            ticket = ticketOf(p.location) ?? ticketOf(p.finalUrl)
            if ticket == nil {
                if p.code == 423 { throw BuptClientError.message("认证服务返回 423（临时锁定，请稍后再试）") }
                if p.code == 401 || p.code == 200 { throw BuptClientError.message("统一身份认证未通过（学工号或密码错误，HTTP \(p.code)）") }
                throw BuptClientError.message("门户认证未返回 ticket（HTTP \(p.code)）")
            }
        }

        let r3 = try await httpReq(url: "\(ptBase)?ticket=\(urlEncode(ticket!))", followRedirects: true, stopOnTicket: false, upgradeHttpOnCas: false, externalJar: jar, maxHops: 8)
        if isPortalLoginPage(r3.body) || jar.count(forHost: ptHost) == 0 {
            throw BuptClientError.message("门户会话未能建立（返回登录页或无 cookie）")
        }
        return jar
    }

    private static func ptFetchHtml(url: String, user: String, pwd: String, cachedCookieJson: String) async throws -> (String, String) {
        var jar = HostCookieJar(jsonString: cachedCookieJson)
        if jar.header(forHost: ptHost).isEmpty && !user.trimmingCharacters(in: .whitespaces).isEmpty && !pwd.isEmpty {
            jar = try await portalLoginJar(user: user, pwd: pwd)
        }
        var r = try await httpReq(url: url, headers: ["Referer": ptBase], followRedirects: false, externalJar: jar)
        let bad = (300...399).contains(r.code) || r.code != 200 || isPortalLoginPage(r.body) || r.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if bad {
            guard !user.trimmingCharacters(in: .whitespaces).isEmpty, !pwd.isEmpty else {
                throw BuptClientError.message("需要信息门户登录凭据（请在设置中填学工号和密码）")
            }
            jar = try await portalLoginJar(user: user, pwd: pwd)
            r = try await httpReq(url: url, headers: ["Referer": ptBase], followRedirects: false, externalJar: jar)
            if r.code != 200 || isPortalLoginPage(r.body) {
                throw BuptClientError.message("门户返回 HTTP \(r.code)（需要登录态或认证失败）")
            }
        }
        return (r.body, jar.toJsonString())
    }

    static func syncPortalNews(user: String, pwd: String, kind: String, page: Int = 1, cachedCookieJson: String = "") async throws -> ([PortalArticle], String) {
        let baseUrl = (kind == "lecture")
            ? "\(ptBase)hy_list.jsp?urltype=tree.TreeTempUrl&wbtreeid=1300"
            : "\(ptBase)list.jsp?urltype=tree.TreeTempUrl&wbtreeid=1154"
        let listUrl = page > 1 ? "\(baseUrl)&PAGENUM=\(page)" : baseUrl
        let (html, nextCookie) = try await ptFetchHtml(url: listUrl, user: user, pwd: pwd, cachedCookieJson: cachedCookieJson)

        var out: [PortalArticle] = []
        var seenUrl = Set<String>()
        let base = URL(string: ptBase)

        if kind == "lecture" {
            let matches = regexMatches(#"<tr[^>]*class=["'][^"']*hyitem[^"']*["'][^>]*>([\s\S]{0,1600}?)</tr>"#, in: html, caseInsensitive: true)
            for m in matches {
                guard let r1 = Range(m.range(at: 1), in: html) else { continue }
                let blk = String(html[r1])
                guard let rawHref = regexFirstGroup(#"href\s*=\s*["']([^"']*hy_content[^"']*)["']"#, in: blk, caseInsensitive: true) else { continue }
                let href = htmlUnescape(rawHref)
                let abs = URL(string: href, relativeTo: base)?.absoluteString ?? href
                if !seenUrl.insert(abs).inserted { continue }
                let rawTitle = regexFirstGroup(#"<a[^>]+title=["']([^"']*)["']"#, in: blk, caseInsensitive: true)
                    ?? regexFirstGroup(#"<a[^>]*>([\s\S]{0,300}?)</a>"#, in: blk, caseInsensitive: true) ?? ""
                let title = stripHtml(rawTitle)
                if title.isEmpty { continue }
                let whereStr = stripHtml(regexFirstGroup(#"timedatedown[^>]*>([\s\S]{0,80}?)</"#, in: blk, caseInsensitive: true) ?? "")
                let dateRaw = stripHtml(regexFirstGroup(#"timedateup[^>]*>([\s\S]{0,60}?)</"#, in: blk, caseInsensitive: true) ?? "")
                let date = !dateRaw.isEmpty ? dateRaw : (regexFirstGroup(#"(\d{4}-\d{2}-\d{2})"#, in: stripHtml(blk)) ?? "")
                let id = regexFirstGroup(#"wbnewsid=(\d+)"#, in: abs) ?? String(md5Hex(abs).prefix(12))
                out.append(PortalArticle(id: id, kind: kind, title: title, url: abs, dept: whereStr, date: date))
            }
        } else {
            let matches = regexMatches(#"<li[^>]*>\s*<a[^>]+href\s*=\s*["']([^"']*content\.jsp[^"']*)["'][^>]*>([\s\S]{0,360}?)</a>([\s\S]{0,500}?)</li>"#, in: html, caseInsensitive: true)
            for m in matches {
                guard let r1 = Range(m.range(at: 1), in: html),
                      let r2 = Range(m.range(at: 2), in: html),
                      let r3 = Range(m.range(at: 3), in: html) else { continue }
                let href = htmlUnescape(String(html[r1]))
                let abs = URL(string: href, relativeTo: base)?.absoluteString ?? href
                if !seenUrl.insert(abs).inserted { continue }
                let title = stripHtml(String(html[r2]))
                if title.isEmpty { continue }
                let tail = String(html[r3])
                let dept = stripHtml(regexFirstGroup(#"class=["']author["'][^>]*>([\s\S]{0,100}?)</"#, in: tail, caseInsensitive: true) ?? "")
                let dateRaw = stripHtml(regexFirstGroup(#"class=["']time["'][^>]*>([\s\S]{0,60}?)</"#, in: tail, caseInsensitive: true) ?? "")
                let date = !dateRaw.isEmpty ? dateRaw : (regexFirstGroup(#"(\d{4}-\d{2}-\d{2})"#, in: stripHtml(tail)) ?? "")
                let id = regexFirstGroup(#"wbnewsid=(\d+)"#, in: abs) ?? String(md5Hex(abs).prefix(12))
                out.append(PortalArticle(id: id, kind: kind, title: title, url: abs, dept: dept, date: date))
            }
        }

        if out.isEmpty {
            let matches = regexMatches(#"<a[^>]+href=["']([^"']*(?:content\.jsp|hy_content)[^"']*)["'][^>]*>(.*?)</a>"#, in: html, caseInsensitive: true, dotMatchesLineSeparators: true)
            for m in matches {
                guard let r1 = Range(m.range(at: 1), in: html),
                      let r2 = Range(m.range(at: 2), in: html) else { continue }
                let href = htmlUnescape(String(html[r1]))
                let abs = URL(string: href, relativeTo: base)?.absoluteString ?? href
                if !seenUrl.insert(abs).inserted { continue }
                let title = stripHtml(String(html[r2]))
                if title.count < 3 { continue }
                let id = regexFirstGroup(#"wbnewsid=(\d+)"#, in: abs) ?? String(md5Hex(abs).prefix(12))
                out.append(PortalArticle(id: id, kind: kind, title: title, url: abs, date: ""))
                if out.count >= 40 { break }
            }
        }
        return (out, nextCookie)
    }

    static func fetchPortalDetail(user: String, pwd: String, article: PortalArticle, cachedCookieJson: String) async throws -> (PortalArticle, String) {
        let (html, nextCookie) = try await ptFetchHtml(url: article.url, user: user, pwd: pwd, cachedCookieJson: cachedCookieJson)
        let base = URL(string: article.url) ?? URL(string: ptBase)

        var bodyHtml = html
        if let m = regexFirstGroup(#"<div[^>]+id=["']vsb_content[^"']*["'][^>]*>([\s\S]{10,40000}?)</div>\s*(?:<div|<form|<!--)"#, in: html, caseInsensitive: true) {
            bodyHtml = m
        } else if let m = regexFirstGroup(#"<div[^>]+class=["'][^"']*v_news_content[^"']*["'][^>]*>([\s\S]{10,40000}?)</div>"#, in: html, caseInsensitive: true) {
            bodyHtml = m
        }

        var blocks: [PortalBlock] = []
        // Extract images and paragraphs in order
        let tokenMatches = regexMatches(#"(<img[^>]+src=["'][^"']+["'][^>]*>|<p[^>]*>[\s\S]*?</p>|<br\s*/?>)"#, in: bodyHtml, caseInsensitive: true)
        if tokenMatches.isEmpty {
            let plain = stripHtml(bodyHtml)
            for line in plain.components(separatedBy: .newlines) {
                let s = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { blocks.append(PortalBlock(type: "p", text: s)) }
            }
        } else {
            for m in tokenMatches {
                guard let r = Range(m.range, in: bodyHtml) else { continue }
                let tok = String(bodyHtml[r])
                if tok.lowercased().hasPrefix("<img") {
                    if let src = regexFirstGroup(#"src=["']([^"']+)["']"#, in: tok, caseInsensitive: true) {
                        let abs = URL(string: htmlUnescape(src), relativeTo: base)?.absoluteString ?? src
                        blocks.append(PortalBlock(type: "img", src: abs))
                    }
                } else {
                    // Check if paragraph contains images too
                    let imgs = regexMatches(#"src=["']([^"']+)["']"#, in: tok, caseInsensitive: true)
                    for im in imgs {
                        if let ir = Range(im.range(at: 1), in: tok) {
                            let src = htmlUnescape(String(tok[ir]))
                            let abs = URL(string: src, relativeTo: base)?.absoluteString ?? src
                            blocks.append(PortalBlock(type: "img", src: abs))
                        }
                    }
                    let txt = stripHtml(tok)
                    if !txt.isEmpty { blocks.append(PortalBlock(type: "p", text: txt)) }
                }
            }
        }

        var attachments: [PortalAttachment] = []
        var seenAtt = Set<String>()
        let attMatches = regexMatches(#"<a[^>]+href=["']([^"']*(?:DownloadAttachUrl|system/_content/download|\.pdf|\.doc|\.docx|\.xls|\.xlsx|\.zip|\.rar)[^"']*)["'][^>]*>([\s\S]{0,200}?)</a>"#, in: html, caseInsensitive: true)
        for m in attMatches {
            guard let r1 = Range(m.range(at: 1), in: html), let r2 = Range(m.range(at: 2), in: html) else { continue }
            let abs = URL(string: htmlUnescape(String(html[r1])), relativeTo: base)?.absoluteString ?? String(html[r1])
            if !seenAtt.insert(abs).inserted { continue }
            let name = stripHtml(String(html[r2]))
            attachments.append(PortalAttachment(name: name.isEmpty ? "附件" : name, url: abs))
        }

        var updated = article
        updated.blocks = blocks
        updated.attachments = attachments
        updated.bodyText = blocks.filter { $0.type == "p" }.map { $0.text }.joined(separator: "\n\n")
        return (updated, nextCookie)
    }

    static func fetchPortalImageData(user: String, pwd: String, imgUrl: String, cachedCookieJson: String) async throws -> (Data, String)? {
        var jar = HostCookieJar(jsonString: cachedCookieJson)
        if jar.header(forHost: ptHost).isEmpty && !user.trimmingCharacters(in: .whitespaces).isEmpty && !pwd.isEmpty {
            jar = try await portalLoginJar(user: user, pwd: pwd)
        }
        var res = try await httpReqBytes(url: imgUrl, headers: ["Referer": ptBase], externalJar: jar)
        if res.stoppedOnCas || res.code == 401 || res.code == 403 {
            guard !user.trimmingCharacters(in: .whitespaces).isEmpty, !pwd.isEmpty else { return nil }
            jar = try await portalLoginJar(user: user, pwd: pwd)
            res = try await httpReqBytes(url: imgUrl, headers: ["Referer": ptBase], externalJar: jar)
        }
        guard res.code == 200, !res.data.isEmpty else { return nil }
        return (res.data, jar.toJsonString())
    }

    // MARK: - 5. 教务系统 (JWGL)

    static func jwEncodeInp(_ input: String) -> String {
        let bytes = Array(input.utf8)
        var out = ""
        var i = 0
        while i < bytes.count {
            let c1 = Int(bytes[i]); i += 1
            let has2 = i < bytes.count
            let c2 = has2 ? Int(bytes[i]) : -1; if has2 { i += 1 }
            let has3 = i < bytes.count
            let c3 = has3 ? Int(bytes[i]) : -1; if has3 { i += 1 }

            let enc1 = (c1 >> 2) & 0x3F
            let enc2 = ((c1 & 3) << 4) | (has2 ? ((c2 >> 4) & 0xF) : 0)
            let enc3 = !has2 ? 64 : (((c2 & 15) << 2) | (has3 ? ((c3 >> 6) & 3) : 0))
            let enc4 = (!has2 || !has3) ? 64 : (c3 & 63)

            out.append(jwKey[enc1])
            out.append(jwKey[enc2])
            out.append(jwKey[enc3])
            out.append(jwKey[enc4])
        }
        return out
    }

    private static func jwHttpFollow(url: String, method: String = "GET", jar: HostCookieJar, body: String? = nil) async throws -> HttpResp {
        return try await httpReq(
            url: url,
            method: method,
            headers: body != nil ? ["Referer": "\(jwBase)/jsxsd/", "Content-Type": "application/x-www-form-urlencoded"] : ["Referer": "\(jwBase)/jsxsd/"],
            body: body,
            followRedirects: true,
            externalJar: jar,
            maxHops: 6
        )
    }

    private static func jwIsLoginPage(_ html: String) -> Bool {
        html.contains("id=\"userAccount\"") || html.contains("name=\"encoded\"") || html.contains("请先登录系统")
    }

    private static func jwLoginToSession(user: String, pwd: String, jar: HostCookieJar, trace: inout [String]) async throws {
        trace.append("① 打开教务系统登录页")
        _ = try await jwHttpFollow(url: "\(jwBase)/jsxsd/", jar: jar)
        let enc = "\(jwEncodeInp(user))%%%\(jwEncodeInp(pwd))"
        let form = formEncode(["userAccount": user, "userPassword": "", "encoded": enc])
        trace.append("② 提交账号密码（encoded 编码）")
        let loginRes = try await jwHttpFollow(url: "\(jwBase)/jsxsd/xk/LoginToXk", method: "POST", jar: jar, body: form)
        guard loginRes.code == 200 else { throw BuptClientError.message("登录接口返回 HTTP \(loginRes.code)") }
        if jwIsLoginPage(loginRes.body) {
            let why = stripHtml(regexFirstGroup(#"id=["']showMsg["'][^>]*>([\s\S]{0,160}?)</"#, in: loginRes.body, caseInsensitive: true) ?? "")
            throw BuptClientError.message(why.isEmpty ? "登录后又回到登录页（账号或密码错误）" : "教务系统提示：\(why)")
        }
        trace.append("   ↳ 登录通过（\(loginRes.body.count) 字节）")
        _ = try? await jwHttpFollow(url: "\(jwBase)/jsxsd/framework/xsMain.jsp", jar: jar)
    }

    static func testJwLogin(user: String, pwd: String) async throws -> [String] {
        let u = user.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, !pwd.isEmpty else { throw BuptClientError.message("请填写教务系统账号和密码") }
        let jar = HostCookieJar()
        let df = DateFormatter(); df.dateFormat = "HH:mm:ss"
        var trace = ["开始测登录：\(df.string(from: Date()))"]
        try await jwLoginToSession(user: u, pwd: pwd, jar: jar, trace: &trace)
        trace.append("✓ 登录成功（仅验证账号，未覆写课表）")
        return trace
    }

    struct TimetableFetchResult {
        let timetable: TimetableData
        let startMonday: String
        let totalWeeks: Int
        let trace: [String]
    }

    static func fetchJwTimetable(
        user: String,
        pwd: String,
        fallbackPeriods: [PeriodSlot],
        fallbackStartMonday: String,
        fallbackTotalWeeks: Int
    ) async throws -> TimetableFetchResult {
        let u = user.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, !pwd.isEmpty else { throw BuptClientError.message("请填写教务系统账号和密码") }
        let jar = HostCookieJar()
        let df = DateFormatter(); df.dateFormat = "HH:mm:ss"
        var trace = ["开始更新课表：\(df.string(from: Date()))"]

        try await jwLoginToSession(user: u, pwd: pwd, jar: jar, trace: &trace)

        trace.append("③ 请求学期理论课表 /xskb/xskb_list.do")
        let kbRes = try await jwHttpFollow(url: "\(jwBase)/jsxsd/xskb/xskb_list.do", jar: jar)
        if kbRes.code != 200 || jwIsLoginPage(kbRes.body) {
            throw BuptClientError.message("课表页拉取失败（HTTP \(kbRes.code)）")
        }
        trace.append("   ↳ 课表页到手（\(kbRes.body.count) 字节）")

        var mainStart = ""
        var mainWeeks = 0
        var mainCurWeek = -1
        do {
            let mainRes = try await jwHttpFollow(url: "\(jwBase)/jsxsd/framework/xsMain_new.jsp?t1=1", jar: jar)
            if mainRes.code == 200 && !jwIsLoginPage(mainRes.body) {
                let info = parseJwMainWeekInfo(mainRes.body)
                mainStart = info.0
                mainWeeks = info.1
                mainCurWeek = info.2
                if !mainStart.isEmpty {
                    trace.append("   ↳ 教务首页当前第 \(mainCurWeek) 周 / 共 \(mainWeeks) 周 → 第 1 周周一 \(mainStart)")
                }
            }
        } catch {
            trace.append("   ! 教务首页周次校准失败（将回退周历解析）：\(error.localizedDescription)")
        }

        var weeksHtml = ""
        do {
            let wkRes = try await jwHttpFollow(url: "\(jwBase)/jsxsd/jxzl/jxzl_query", jar: jar)
            if wkRes.code == 200 {
                weeksHtml = wkRes.body
                trace.append("④ 教学周历页到手（\(weeksHtml.count) 字节）")
            }
        } catch {
            trace.append("   ! 周历拉取失败（将使用兜底开学日期）：\(error.localizedDescription)")
        }

        let (parsedStart, parsedWeeks, parsedSemLabel) = parseJwWeeksPage(weeksHtml)
        var calibratedJxzlStart = parsedStart
        if mainStart.isEmpty && !parsedStart.isEmpty {
            do {
                let probeRes = try await jwHttpFollow(url: "\(jwBase)/jsxsd/framework/main_index_loadkb.jsp?rq=\(parsedStart)", jar: jar)
                if probeRes.code == 200 && !jwIsLoginPage(probeRes.body),
                   let probeWeek = parseJwLoadKbWeek(probeRes.body),
                   probeWeek >= 0 && probeWeek <= 2 && probeWeek != 1,
                   let baseDate = TodoEngine.parseDate(parsedStart),
                   let adjusted = Calendar(identifier: .gregorian).date(byAdding: .day, value: (1 - probeWeek) * 7, to: baseDate) {
                    calibratedJxzlStart = TodoEngine.formatDate(adjusted)
                    trace.append("   ↳ 周历基准日期 \(parsedStart) 实为第 \(probeWeek) 周，已校正第 1 周周一为 \(calibratedJxzlStart)")
                }
            } catch {}
        }

        let parsed = try parseJwKbHtml(kbRes.body, periods: fallbackPeriods, defaultTotalWeeks: max(fallbackTotalWeeks, 19))
        trace.append("⑤ 解析出 \(parsed.count) 条课程")

        var maxCourseWeek = 0
        for item in parsed {
            for m in regexMatches(#"(\d+)"#, in: item.weeks) {
                if let r = Range(m.range(at: 1), in: item.weeks), let n = Int(item.weeks[r]) {
                    if n > maxCourseWeek { maxCourseWeek = n }
                }
            }
        }

        let finalStart = !mainStart.isEmpty ? mainStart : (!calibratedJxzlStart.isEmpty ? calibratedJxzlStart : (!fallbackStartMonday.isEmpty ? fallbackStartMonday : "2026-08-31"))
        let calWeeks = mainWeeks > 0 ? mainWeeks : parsedWeeks
        let finalWeeks: Int
        if calWeeks > 0 && maxCourseWeek > 0 { finalWeeks = min(max(max(calWeeks, maxCourseWeek), 16), 28) }
        else if maxCourseWeek > 0 { finalWeeks = min(max(maxCourseWeek, 16), 28) }
        else if calWeeks > 0 { finalWeeks = min(max(calWeeks, 16), 28) }
        else if fallbackTotalWeeks > 0 { finalWeeks = fallbackTotalWeeks }
        else { finalWeeks = 19 }

        if mainStart.isEmpty && calibratedJxzlStart.isEmpty { trace.append("   ! 未识别出第 1 周，使用兜底「\(finalStart)」") }
        else { trace.append("   ✓ 开学第 1 周周一：\(finalStart) · 共 \(finalWeeks) 周") }

        let td = TimetableData(
            semester: "在线同步",
            semesterLabel: parsedSemLabel.isEmpty ? "教务系统在线课表" : parsedSemLabel,
            startMonday: finalStart,
            totalWeeks: finalWeeks,
            fetched: TodoEngine.todayKey(),
            source: "教务系统（jwgl.bupt.edu.cn）",
            periods: fallbackPeriods,
            courses: parsed
        )
        return TimetableFetchResult(timetable: td, startMonday: finalStart, totalWeeks: finalWeeks, trace: trace)
    }

    private static func parseJwMainWeekInfo(_ html: String, fallbackDate: Date = Date()) -> (String, Int, Int) {
        if html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return ("", 0, -1) }
        let scope = regexFirstGroup(#"id=["']li_showWeek["'][^>]*>([\s\S]{0,400}?)</div>"#, in: html, caseInsensitive: true) ?? html
        guard let wkMatch = regexMatches(#"第\s*(\d+)\s*周(?:</[^>]+>|\s)*[/／]\s*(\d+)\s*周"#, in: scope).first,
              wkMatch.numberOfRanges >= 3,
              let curR = Range(wkMatch.range(at: 1), in: scope),
              let totR = Range(wkMatch.range(at: 2), in: scope),
              let curWeek = Int(scope[curR]),
              let totalWeeks = Int(scope[totR]),
              curWeek >= 0 && totalWeeks >= 1 else {
            return ("", 0, -1)
        }
        let rqStr = regexFirstGroup(#"<input[^>]*id=["']rq["'][^>]*value=["'](\d{4}-\d{2}-\d{2})["']"#, in: html, caseInsensitive: true)
            ?? regexFirstGroup(#"<input[^>]*value=["'](\d{4}-\d{2}-\d{2})["'][^>]*id=["']rq["']"#, in: html, caseInsensitive: true)
        let refDate = rqStr.flatMap { TodoEngine.parseDate($0) } ?? fallbackDate
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let iso = TodoEngine.isoWeekday(refDate)
        guard let refMon = cal.date(byAdding: .day, value: -(iso - 1), to: refDate),
              let week1Mon = cal.date(byAdding: .day, value: -(curWeek - 1) * 7, to: refMon) else {
            return ("", 0, -1)
        }
        return (TodoEngine.formatDate(week1Mon), totalWeeks, curWeek)
    }

    private static func parseJwLoadKbWeek(_ html: String) -> Int? {
        guard let raw = regexFirstGroup(#"第\s*(\d+)\s*周"#, in: html) else { return nil }
        return Int(raw)
    }

    private static func parseJwWeeksPage(_ html: String) -> (String, Int, String) {
        if html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return ("", 0, "") }
        let plain = stripHtml(html)
        var semLabel = ""
        if let m = regexMatches(#"(20\d{2})\s*[-－]\s*(20\d{2})\s*学年\s*第?\s*([一二12])\s*学期"#, in: plain).first,
           m.numberOfRanges >= 4,
           let r1 = Range(m.range(at: 1), in: plain),
           let r2 = Range(m.range(at: 2), in: plain),
           let r3 = Range(m.range(at: 3), in: plain) {
            let t = (plain[r3] == "一" || plain[r3] == "1") ? "1" : "2"
            semLabel = "\(plain[r1])-\(plain[r2]) 学年 第 \(t) 学期"
        }
        struct WeekRow { let rawLabel: String; let weekNo: Int; let monday: Date? }
        var weekRows: [WeekRow] = []
        let tableHtml = regexFirstGroup(#"<table[^>]*id=["']kbtable["'][^>]*>([\s\S]*?)</table>"#, in: html, caseInsensitive: true)
            ?? regexFirstGroup(#"<table[^>]*>([\s\S]*?\d{4}年\d{1,2}月\d{1,2}[\s\S]*?)</table>"#, in: html, caseInsensitive: true)
            ?? ""
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        if !tableHtml.isEmpty {
            let rows = regexMatches(#"<tr[^>]*>([\s\S]*?)</tr>"#, in: tableHtml, caseInsensitive: true)
            for rm in rows {
                guard let rr = Range(rm.range(at: 1), in: tableHtml) else { continue }
                let rowStr = String(tableHtml[rr])
                let cells = regexMatches(#"<(?:td|th)([^>]*)>([\s\S]*?)</(?:td|th)>"#, in: rowStr, caseInsensitive: true)
                if cells.count < 2 { continue }
                guard let c0r = Range(cells[0].range(at: 2), in: rowStr) else { continue }
                let rawLabel = stripHtml(String(rowStr[c0r])).trimmingCharacters(in: .whitespacesAndNewlines)
                let wn = rawLabel.replacingOccurrences(of: #"[^\d]"#, with: "", options: .regularExpression)
                guard let weekNo = Int(wn) else { continue }
                var rowMonday: Date? = nil
                for c in 1..<cells.count {
                    guard let ar = Range(cells[c].range(at: 1), in: rowStr) else { continue }
                    let attrs = String(rowStr[ar])
                    if let dm = regexMatches(#"(\d{4})[年-](\d{1,2})[月-](\d{1,2})"#, in: attrs).first,
                       dm.numberOfRanges >= 4,
                       let yR = Range(dm.range(at: 1), in: attrs),
                       let mR = Range(dm.range(at: 2), in: attrs),
                       let dR = Range(dm.range(at: 3), in: attrs),
                       let y = Int(attrs[yR]), let mo = Int(attrs[mR]), let da = Int(attrs[dR]) {
                        if let dt = cal.date(from: DateComponents(year: y, month: mo, day: da)) {
                            let iso = TodoEngine.isoWeekday(dt)
                            rowMonday = cal.date(byAdding: .day, value: -(iso - 1), to: dt)
                            break
                        }
                    }
                }
                weekRows.append(WeekRow(rawLabel: rawLabel, weekNo: weekNo, monday: rowMonday))
            }
        }
        guard !weekRows.isEmpty else { return ("", 0, semLabel) }
        let maxWeekNo = weekRows.map(\.weekNo).max() ?? 0
        let hasZeroRow = weekRows.contains { $0.weekNo == 0 }
        let isBareOneBasedWithWeek0 = !hasZeroRow && (weekRows.first.map { $0.weekNo == 1 && !$0.rawLabel.contains("周") } ?? false)
        if isBareOneBasedWithWeek0 {
            let mon = weekRows.first { $0.weekNo == 2 && $0.monday != nil }?.monday
                ?? weekRows.first { $0.monday != nil }?.monday.flatMap { cal.date(byAdding: .day, value: 7, to: $0) }
            let startStr = mon.map { TodoEngine.formatDate($0) } ?? ""
            return (startStr, max(1, maxWeekNo - 1), semLabel)
        } else {
            let startStr = weekRows.first { $0.weekNo >= 1 && $0.monday != nil }?.monday.map { TodoEngine.formatDate($0) } ?? ""
            return (startStr, maxWeekNo, semLabel)
        }
    }

    private static func jwNormWeeks(_ src: String) -> String {
        let odd = src.range(of: #"[（(]\s*单\s*[)）]|单周"#, options: .regularExpression) != nil
        let even = src.range(of: #"[（(]\s*双\s*[)）]|双周"#, options: .regularExpression) != nil
        guard let body = regexFirstGroup(#"(\d{1,2}(?:\s*[-－—~]\s*\d{1,2})?(?:\s*[,，、]\s*\d{1,2}(?:\s*[-－—~]\s*\d{1,2})?)*)\s*[（(]?\s*周\s*[)）]?"#, in: src) else {
            return ""
        }
        let norm = body
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "、", with: ",")
            .replacingOccurrences(of: "－", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "~", with: "-")
            .replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
        return "\(norm)(周)" + (odd ? "(单)" : (even ? "(双)" : ""))
    }

    private static func jwPeriodRange(_ text: String) -> (Int, Int)? {
        guard let grp = regexFirstGroup(#"\[\s*(\d{1,2}(?:\s*-\s*\d{1,2})*)\s*节\s*]"#, in: text) else { return nil }
        let nums = grp.split(separator: "-").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }.filter { $0 > 0 }
        guard let mn = nums.min(), let mx = nums.max() else { return nil }
        return (mn, mx)
    }

    private static func parseJwKbHtml(_ html: String, periods: [PeriodSlot], defaultTotalWeeks: Int) throws -> [CourseScheduleItem] {
        var kbTable = ""
        if let m = regexMatches(#"<table[^>]*id=["']kbtable["'][^>]*>[\s\S]*?</table>"#, in: html, caseInsensitive: true).first,
           let r = Range(m.range, in: html) {
            kbTable = String(html[r])
        } else {
            for m in regexMatches(#"<table[^>]*>[\s\S]*?</table>"#, in: html, caseInsensitive: true) {
                if let r = Range(m.range, in: html), html[r].contains("星期一") {
                    kbTable = String(html[r]); break
                }
            }
        }
        guard !kbTable.isEmpty else { throw BuptClientError.message("课表页中未找到课程表格（登录可能未生效）") }

        struct GridCell { let rawHtml: String; let rs: Int; let r0: Int }
        var grid: [[GridCell?]] = []
        func ensureCell(_ r: Int, _ c: Int) {
            while grid.count <= r { grid.append([]) }
            while grid[r].count <= c { grid[r].append(nil) }
        }

        let rows = regexMatches(#"<tr[^>]*>([\s\S]*?)</tr>"#, in: kbTable, caseInsensitive: true)
        for (ri, rm) in rows.enumerated() {
            guard let rr = Range(rm.range(at: 1), in: kbTable) else { continue }
            let rowStr = String(kbTable[rr])
            var c = 0
            for cm in regexMatches(#"<(?:td|th)([^>]*)>([\s\S]*?)</(?:td|th)>"#, in: rowStr, caseInsensitive: true) {
                ensureCell(ri, c)
                while grid[ri][c] != nil { c += 1; ensureCell(ri, c) }
                let attrs = Range(cm.range(at: 1), in: rowStr).map { String(rowStr[$0]) } ?? ""
                let body = Range(cm.range(at: 2), in: rowStr).map { String(rowStr[$0]) } ?? ""
                let rs = Int(regexFirstGroup(#"rowspan\s*=\s*["']?(\d+)"#, in: attrs, caseInsensitive: true) ?? "1") ?? 1
                let cs = Int(regexFirstGroup(#"colspan\s*=\s*["']?(\d+)"#, in: attrs, caseInsensitive: true) ?? "1") ?? 1
                for dr in 0..<rs {
                    for dc in 0..<cs {
                        ensureCell(ri + dr, c + dc)
                        grid[ri + dr][c + dc] = GridCell(rawHtml: body, rs: rs, r0: ri)
                    }
                }
                c += cs
            }
        }

        var wdByCol: [Int: Int] = [:]
        var headerRows = Set<Int>()
        for r in 0..<min(grid.count, 4) {
            for (ci, cell) in grid[r].enumerated() {
                guard let cell else { continue }
                let txt = stripHtml(cell.rawHtml).replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
                if let ch = regexFirstGroup(#"(?:星期|周)([一二三四五六日天])"#, in: txt) {
                    let wd: Int? = switch ch {
                    case "一": 1; case "二": 2; case "三": 3; case "四": 4; case "五": 5; case "六": 6; case "日", "天": 7
                    default: nil
                    }
                    if let wd {
                        wdByCol[ci] = wd
                        headerRows.insert(cell.r0)
                    }
                }
            }
            if wdByCol.count >= 5 { break }
        }
        guard !wdByCol.isEmpty else { throw BuptClientError.message("未能识别课表星期列") }

        var periodOfRow: [Int: Int] = [:]
        var firstDataRow = -1
        for ri in grid.indices {
            if headerRows.contains(ri) { continue }
            guard let cell0 = grid[ri].first ?? nil else { continue }
            let txt0 = stripHtml(cell0.rawHtml)
            var pn = Int(regexFirstGroup(#"第\s*(\d{1,2})\s*节"#, in: txt0) ?? "")
                ?? Int(regexFirstGroup(#"^\s*(\d{1,2})\s*$"#, in: txt0) ?? "")
                ?? Int(regexFirstGroup(#"(\d{1,2})\s*[-－~]\s*\d{1,2}\s*节"#, in: txt0) ?? "")
                ?? 0
            if pn == 0, let m = regexMatches(#"(\d{1,2}):(\d{2})"#, in: txt0).first,
               let r1 = Range(m.range(at: 1), in: txt0), let r2 = Range(m.range(at: 2), in: txt0),
               let hh = Int(txt0[r1]), let mm = Int(txt0[r2]) {
                let mins = hh * 60 + mm
                for p in periods {
                    let st = p.time.split(separator: "-").first.map(String.init) ?? ""
                    if let pm = regexMatches(#"(\d{1,2}):(\d{2})"#, in: st).first,
                       let pr1 = Range(pm.range(at: 1), in: st), let pr2 = Range(pm.range(at: 2), in: st),
                       let ph = Int(st[pr1]), let pmm = Int(st[pr2]), ph * 60 + pmm == mins {
                        pn = p.no; break
                    }
                }
            }
            if pn == 0, let bn = Int(regexFirstGroup(#"(\d{1,2})\s*大节"#, in: txt0) ?? "") {
                pn = bn * 2 - 1
            }
            if pn > 0 {
                periodOfRow[ri] = pn
                if firstDataRow < 0 { firstDataRow = ri }
            }
        }
        if firstDataRow < 0 { firstDataRow = 1 }

        var rawList: [CourseScheduleItem] = []
        let skipTitleRe = #"^(教师|老师|任课|任课教师|主讲|周次|周次\(节次\)|教室|地点|上课地点|课程|课程名称|名称)$"#

        for ri in firstDataRow..<grid.count {
            if headerRows.contains(ri) { continue }
            guard let startRowPeriod = periodOfRow[ri] else { continue }
            for (ci, g) in grid[ri].enumerated() {
                guard let g, g.r0 == ri, let wd = wdByCol[ci] else { continue }
                var blocks: [String] = []
                for m in regexMatches(#"<div[^>]+class=["'][^"']*\bkbcontent\b[^"']*["'][^>]*>([\s\S]*?)</div>"#, in: g.rawHtml, caseInsensitive: true) {
                    if let rFull = Range(m.range, in: g.rawHtml), g.rawHtml[rFull].contains("sykb") { continue }
                    if let r1 = Range(m.range(at: 1), in: g.rawHtml) {
                        let b = String(g.rawHtml[r1])
                        if !stripHtml(b).isEmpty { blocks.append(b) }
                    }
                }
                if blocks.isEmpty {
                    for m in regexMatches(#"<div[^>]+class=["'][^"']*\bkbcontent1\b[^"']*["'][^>]*>([\s\S]*?)</div>"#, in: g.rawHtml, caseInsensitive: true) {
                        if let rFull = Range(m.range, in: g.rawHtml), g.rawHtml[rFull].contains("sykb") { continue }
                        if let r1 = Range(m.range(at: 1), in: g.rawHtml) {
                            let b = String(g.rawHtml[r1])
                            if !stripHtml(b).isEmpty { blocks.append(b) }
                        }
                    }
                }
                for bl in blocks {
                    let subs = bl.replacingOccurrences(of: #"-{5,}"#, with: "\u{0000}", options: .regularExpression).split(separator: "\u{0000}").map(String.init)
                    for subHtml in subs {
                        let titleAttrs = regexMatches(#"title=["']([^"']+)["']"#, in: subHtml, caseInsensitive: true).compactMap { m -> String? in
                            guard let r = Range(m.range(at: 1), in: subHtml) else { return nil }
                            let s = String(subHtml[r]).trimmingCharacters(in: .whitespacesAndNewlines)
                            return (!s.isEmpty && s.range(of: skipTitleRe, options: .regularExpression) == nil) ? s : nil
                        }
                        let withBreaks = subHtml
                            .replacingOccurrences(of: #"<br\s*/?>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
                            .replacingOccurrences(of: #"</(?:p|div|li|tr)>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
                        let lines = stripHtml(withBreaks).components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                        if lines.isEmpty { continue }

                        var name = ""
                        var teacher = ""
                        var weeks = ""
                        var room = ""
                        var range: (Int, Int)? = nil
                        var rest: [String] = []

                        for line in lines {
                            if range == nil { range = jwPeriodRange(line) }
                            let w = jwNormWeeks(line)
                            if !w.isEmpty && weeks.isEmpty { weeks = w }
                            let tM = regexFirstGroup(#"^(?:教师|老师|任课教师|主讲|任课)\s*[:：]\s*(.+)$"#, in: line)
                            if let tM, teacher.isEmpty { teacher = tM.trimmingCharacters(in: .whitespaces) }
                            let lineNoPeriod = line.replacingOccurrences(of: #"\[\s*\d{1,2}(?:\s*-\s*\d{1,2})*\s*节\s*]"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
                            let rM = regexFirstGroup(#"^(?:教室|地点|上课地点|场地|教室地点)\s*[:：]\s*(.+)$"#, in: lineNoPeriod)
                            var lookRoom = ""
                            if let rM { lookRoom = rM.trimmingCharacters(in: .whitespaces) }
                            else if !lineNoPeriod.contains("周") && tM == nil &&
                                (lineNoPeriod.range(of: #"(楼|室|教室|报告厅|体育馆|机房|实验中心|校区|馆|操场)"#, options: .regularExpression) != nil ||
                                 lineNoPeriod.range(of: #"^(?:教[一二三四五六]|科研|沙河)?[A-Za-z]?\d{3}|^教[一二三四五六][-－—]"#, options: .regularExpression) != nil) &&
                                lineNoPeriod.range(of: #"[-－—()（）A-Za-z0-9]"#, options: .regularExpression) != nil {
                                lookRoom = lineNoPeriod
                            }
                            if !lookRoom.isEmpty && room.isEmpty { room = lookRoom }
                            if w.isEmpty && tM == nil && lookRoom.isEmpty { rest.append(line) }
                        }

                        for tv in titleAttrs {
                            if range == nil { range = jwPeriodRange(tv) }
                            if weeks.isEmpty { weeks = jwNormWeeks(tv) }
                            if teacher.isEmpty, let t = regexFirstGroup(#"^(?:教师|老师|任课|主讲)\s*[:：]\s*(.+)$"#, in: tv) { teacher = t.trimmingCharacters(in: .whitespaces) }
                            if room.isEmpty, let rm = regexFirstGroup(#"^(?:教室|地点|上课地点|场地)\s*[:：]\s*(.+)$"#, in: tv) { room = rm.trimmingCharacters(in: .whitespaces) }
                        }

                        if let explicitIdx = rest.firstIndex(where: { $0.range(of: #"^(?:课程|课程名称|名称)\s*[:：]"#, options: .regularExpression) != nil }) {
                            name = rest.remove(at: explicitIdx).replacingOccurrences(of: #"^(?:课程|课程名称|名称)\s*[:：]\s*"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
                        } else if !rest.isEmpty {
                            name = rest.removeFirst()
                        }
                        if teacher.isEmpty && !rest.isEmpty {
                            teacher = rest.removeFirst()
                        }
                        if name.isEmpty { continue }

                        let pStart = range?.0 ?? startRowPeriod
                        let pEnd = range?.1 ?? (startRowPeriod + max(g.rs - 1, 0))
                        let finalWeeks = weeks.isEmpty ? "1-\(defaultTotalWeeks)(周)" : weeks
                        rawList.append(CourseScheduleItem(
                            name: name,
                            teacher: teacher,
                            weekdays: [wd],
                            start: pStart,
                            end: pEnd,
                            weeks: finalWeeks,
                            room: room
                        ))
                    }
                }
            }
        }
        return rawList
    }

    // MARK: - 6. 微教务（学籍 · 考试 · 成绩 · 退补选）

    struct JwGradeSummary {
        let count: Int
        let totalCredits: Double
        let weightedAvgScore: Double
        let weightedGpa: Double
    }

    struct JwSyncAllResult {
        let profile: JwStudentProfile
        let terms: [String]
        let examTerm: String
        let exams: [JwExamItem]
        let grades: [JwGradeItem]
        let courseTerm: String
        let selectedCourses: [JwSelectedCourse]
        let rounds: [JwSelectRound]
        let roundStatusMsg: String
    }

    private static func jwAuthedGet(_ path: String, jar: HostCookieJar) async throws -> String {
        let r = try await jwHttpFollow(url: "\(jwBase)\(path)", jar: jar)
        guard r.code == 200 else { throw BuptClientError.message("教务接口返回 HTTP \(r.code)") }
        if jwIsLoginPage(r.body) { throw BuptClientError.message("教务登录态已失效，请重新同步") }
        return r.body
    }

    private static func jwAuthedPost(_ path: String, params: [String: String], jar: HostCookieJar) async throws -> String {
        let r = try await jwHttpFollow(url: "\(jwBase)\(path)", method: "POST", jar: jar, body: formEncode(params))
        guard r.code == 200 else { throw BuptClientError.message("教务接口返回 HTTP \(r.code)") }
        if jwIsLoginPage(r.body) { throw BuptClientError.message("教务登录态已失效，请重新同步") }
        return r.body
    }

    private static func parseJwSelectOptions(_ html: String, name: String) -> ([String], String) {
        guard let inner = regexFirstGroup(#"<select[^>]*name\s*=\s*["']\#(name)["'][^>]*>([\s\S]*?)</select>"#.replacingOccurrences(of: "\\#(name)", with: name), in: html, caseInsensitive: true) else {
            return ([], "")
        }
        var out: [String] = []
        var sel = ""
        for m in regexMatches(#"<option([^>]*)>([\s\S]*?)</option>"#, in: inner, caseInsensitive: true) {
            let attrs = Range(m.range(at: 1), in: inner).map { String(inner[$0]) } ?? ""
            let body = Range(m.range(at: 2), in: inner).map { stripHtml(String(inner[$0])) } ?? ""
            let val = regexFirstGroup(#"value\s*=\s*["']([^"']*)["']"#, in: attrs, caseInsensitive: true)?.trimmingCharacters(in: .whitespaces) ?? body
            if !val.isEmpty {
                out.append(val)
                if attrs.localizedCaseInsensitiveContains("selected") && sel.isEmpty { sel = val }
            }
        }
        return (out, sel)
    }

    private static func extractJwTable(_ html: String, id: String? = nil) -> (headers: [String], rows: [[String]], rowHtmls: [String]) {
        var tbl = ""
        if let id, let found = regexFirstGroup(#"<table[^>]*id\s*=\s*["']"# + id + #"["'][^>]*>([\s\S]*?)</table>"#, in: html, caseInsensitive: true) {
            tbl = found
        } else if let found = regexFirstGroup(#"<table[^>]*id\s*=\s*["']dataList["'][^>]*>([\s\S]*?)</table>"#, in: html, caseInsensitive: true) {
            tbl = found
        } else if let found = regexFirstGroup(#"<table[^>]*class\s*=\s*["'][^"']*Nsb_r_list[^"']*["'][^>]*>([\s\S]*?)</table>"#, in: html, caseInsensitive: true) {
            tbl = found
        }
        if tbl.isEmpty { return ([], [], []) }

        let trs = regexMatches(#"<tr[^>]*>([\s\S]*?)</tr>"#, in: tbl, caseInsensitive: true)
        if trs.isEmpty { return ([], [], []) }

        func parseCells(_ rowStr: String) -> [String] {
            regexMatches(#"<(t[hd])[^>]*>([\s\S]*?)</\1>"#, in: rowStr, caseInsensitive: true).map { m in
                guard let r = Range(m.range(at: 2), in: rowStr) else { return "" }
                return stripHtml(String(rowStr[r]))
            }
        }

        let headStr = Range(trs[0].range(at: 1), in: tbl).map { String(tbl[$0]) } ?? ""
        let headers = parseCells(headStr)
        var rows: [[String]] = []
        var rowHtmls: [String] = []
        for i in 1..<trs.count {
            let rawRow = Range(trs[i].range(at: 1), in: tbl).map { String(tbl[$0]) } ?? ""
            let cells = parseCells(rawRow)
            if cells.isEmpty { continue }
            let joined = cells.joined()
            if joined.contains("未查询到数据") || joined.contains("没有找到") { continue }
            if cells.count == 1 && headers.count > 1 { continue }
            rows.append(cells)
            rowHtmls.append(rawRow)
        }
        return (headers, rows, rowHtmls)
    }

    private static func jwColIndex(_ headers: [String], _ keys: String...) -> Int {
        for k in keys {
            if let idx = headers.firstIndex(where: { $0.caseInsensitiveCompare(k) == .orderedSame }) { return idx }
        }
        for k in keys {
            if let idx = headers.firstIndex(where: { $0.localizedCaseInsensitiveContains(k) }) { return idx }
        }
        return -1
    }

    private static func cellAt(_ row: [String], _ idx: Int) -> String {
        (idx >= 0 && idx < row.count) ? row[idx].trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    static func parseJwProfileHtml(_ html: String) -> JwStudentProfile {
        var pairs: [String: String] = [:]
        for tr in regexMatches(#"<tr[^>]*>([\s\S]*?)</tr>"#, in: html, caseInsensitive: true) {
            let rowStr = Range(tr.range(at: 1), in: html).map { String(html[$0]) } ?? ""
            let cells = regexMatches(#"<(?:td|th)[^>]*>([\s\S]*?)</(?:td|th)>"#, in: rowStr, caseInsensitive: true).map { m in
                Range(m.range(at: 1), in: rowStr).map { stripHtml(String(rowStr[$0])) } ?? ""
            }
            var i = 0
            while i + 1 < cells.count {
                let k = cells[i].trimmingCharacters(in: CharacterSet(charactersIn: "：: "))
                let v = cells[i + 1].trimmingCharacters(in: .whitespacesAndNewlines)
                if !k.isEmpty && !v.isEmpty && pairs[k] == nil { pairs[k] = v }
                i += 2
            }
        }
        return JwStudentProfile(
            name: pairs["姓名"] ?? "",
            studentId: pairs["学号"] ?? "",
            college: !(pairs["学院"] ?? "").isEmpty ? (pairs["学院"] ?? "") : (pairs["院系"] ?? ""),
            major: !(pairs["校内专业"] ?? "").isEmpty ? (pairs["校内专业"] ?? "") : (pairs["部颁专业名称"] ?? ""),
            className: pairs["班级"] ?? ""
        )
    }

    private static func extractExamDateTime(_ timeText: String) -> (String, String, String) {
        if let m = regexMatches(#"(\d{4}-\d{2}-\d{2})\s+(\d{2}:\d{2})\s*[~至-]\s*(?:\d{4}-\d{2}-\d{2}\s+)?(\d{2}:\d{2})"#, in: timeText).first,
           let r1 = Range(m.range(at: 1), in: timeText),
           let r2 = Range(m.range(at: 2), in: timeText),
           let r3 = Range(m.range(at: 3), in: timeText) {
            return (String(timeText[r1]), String(timeText[r2]), String(timeText[r3]))
        }
        let dOnly = regexFirstGroup(#"(\d{4}-\d{2}-\d{2})"#, in: timeText) ?? ""
        return (dOnly, "", "")
    }

    static func parseJwExamsHtml(_ html: String) -> [JwExamItem] {
        let tbl = extractJwTable(html, id: "dataList")
        if tbl.headers.isEmpty { return [] }
        let iCode = jwColIndex(tbl.headers, "课程编号")
        let iName = jwColIndex(tbl.headers, "课程名称")
        let iClassNo = jwColIndex(tbl.headers, "课序号")
        let iTeacher = jwColIndex(tbl.headers, "授课教师", "教师")
        let iTime = jwColIndex(tbl.headers, "考试时间")
        let iCampus = jwColIndex(tbl.headers, "考场所在校区", "校区")
        let iBuilding = jwColIndex(tbl.headers, "考场所在教学楼", "教学楼")
        let iAttr = jwColIndex(tbl.headers, "排考属性")
        let iRoom = jwColIndex(tbl.headers, "考试地点", "考场")
        let iSeat = jwColIndex(tbl.headers, "座位号")
        let iTicket = jwColIndex(tbl.headers, "准考证号")
        let iMethod = jwColIndex(tbl.headers, "考试方式")
        let iDeferred = jwColIndex(tbl.headers, "是否缓考")
        let iRemark = jwColIndex(tbl.headers, "备注")

        var out: [JwExamItem] = []
        for (idx, row) in tbl.rows.enumerated() {
            let name = cellAt(row, iName)
            if name.isEmpty { continue }
            let code = cellAt(row, iCode)
            let timeTxt = cellAt(row, iTime)
            let (sDate, sTime, eTime) = extractExamDateTime(timeTxt)
            out.append(JwExamItem(
                id: "\(code)_\(cellAt(row, iClassNo))_\(idx)",
                courseCode: code,
                courseName: name,
                classNo: cellAt(row, iClassNo),
                teacher: cellAt(row, iTeacher),
                timeText: timeTxt,
                startDate: sDate,
                startTime: sTime,
                endTime: eTime,
                campus: cellAt(row, iCampus),
                building: cellAt(row, iBuilding),
                room: cellAt(row, iRoom),
                seatNo: cellAt(row, iSeat),
                ticketNo: cellAt(row, iTicket),
                arrangeType: cellAt(row, iAttr),
                examMethod: cellAt(row, iMethod),
                deferred: cellAt(row, iDeferred),
                remark: cellAt(row, iRemark)
            ))
        }
        return out
    }

    static func parseJwGradesHtml(_ html: String) -> [JwGradeItem] {
        let tbl = extractJwTable(html, id: "dataList")
        if tbl.headers.isEmpty { return [] }
        let iTerm = jwColIndex(tbl.headers, "开课学期")
        let iCode = jwColIndex(tbl.headers, "课程编号")
        let iName = jwColIndex(tbl.headers, "课程名称")
        let iGroup = jwColIndex(tbl.headers, "分组名")
        let iScore = jwColIndex(tbl.headers, "成绩")
        let iFlag = jwColIndex(tbl.headers, "成绩标识")
        let iCredit = jwColIndex(tbl.headers, "学分")
        let iHours = jwColIndex(tbl.headers, "总学时", "学时")
        let iGpa = jwColIndex(tbl.headers, "绩点")
        let iRetake = jwColIndex(tbl.headers, "补重学期")
        let iMode = jwColIndex(tbl.headers, "考核方式")
        let iAttr = jwColIndex(tbl.headers, "课程属性")
        let iNature = jwColIndex(tbl.headers, "课程性质")

        var out: [JwGradeItem] = []
        for (idx, row) in tbl.rows.enumerated() {
            let name = cellAt(row, iName)
            if name.isEmpty { continue }
            let code = cellAt(row, iCode)
            let term = cellAt(row, iTerm)
            let sTxt = cellAt(row, iScore)
            out.append(JwGradeItem(
                id: "\(term)_\(code)_\(idx)",
                term: term,
                courseCode: code,
                courseName: name,
                groupName: cellAt(row, iGroup),
                scoreText: sTxt,
                scoreNum: Double(sTxt),
                scoreFlag: cellAt(row, iFlag),
                credit: Double(cellAt(row, iCredit)) ?? 0.0,
                hours: Double(cellAt(row, iHours)) ?? 0.0,
                gpa: Double(cellAt(row, iGpa)),
                retakeTerm: cellAt(row, iRetake),
                examMode: cellAt(row, iMode),
                courseAttr: cellAt(row, iAttr),
                courseNature: cellAt(row, iNature)
            ))
        }
        return out
    }

    static func jwComputeGradeSummary(_ items: [JwGradeItem]) -> JwGradeSummary {
        var totalCredits = 0.0
        var wScoreCredits = 0.0
        var wScoreSum = 0.0
        var wGpaCredits = 0.0
        var wGpaSum = 0.0
        for item in items where item.credit > 0 {
            totalCredits += item.credit
            if let s = item.scoreNum {
                wScoreCredits += item.credit
                wScoreSum += s * item.credit
            }
            if let g = item.gpa {
                wGpaCredits += item.credit
                wGpaSum += g * item.credit
            }
        }
        return JwGradeSummary(
            count: items.count,
            totalCredits: totalCredits,
            weightedAvgScore: wScoreCredits > 0 ? (wScoreSum / wScoreCredits) : 0.0,
            weightedGpa: wGpaCredits > 0 ? (wGpaSum / wGpaCredits) : 0.0
        )
    }

    static func parseJwSelectedCoursesHtml(_ html: String, term: String) -> [JwSelectedCourse] {
        let tbl = extractJwTable(html, id: "dataList")
        if tbl.headers.isEmpty { return [] }
        let iName = jwColIndex(tbl.headers, "课程名称")
        let iCode = jwColIndex(tbl.headers, "课程编号", "课程号")
        let iTeacher = jwColIndex(tbl.headers, "上课老师", "授课教师", "教师")
        let iHours = jwColIndex(tbl.headers, "总学时", "学时")
        let iCredit = jwColIndex(tbl.headers, "学分")
        let iAttr = jwColIndex(tbl.headers, "课程属性")
        let iNature = jwColIndex(tbl.headers, "课程性质")
        let iExempt = jwColIndex(tbl.headers, "是否免听")
        let iStudy = jwColIndex(tbl.headers, "修读类型")

        var out: [JwSelectedCourse] = []
        for (idx, row) in tbl.rows.enumerated() {
            let name = cellAt(row, iName)
            if name.isEmpty { continue }
            let code = cellAt(row, iCode)
            let raw = idx < tbl.rowHtmls.count ? tbl.rowHtmls[idx] : ""
            let jxId = regexFirstGroup(#"(?:xstkOper|tkOper)\s*\(\s*['"]([^'"]+)['"]"#, in: raw, caseInsensitive: true)
                ?? regexFirstGroup(#"jx0404id\s*=\s*['"]?([^'"&\s]+)"#, in: raw, caseInsensitive: true)
                ?? ""
            out.append(JwSelectedCourse(
                id: "\(term)_\(code)_\(idx)",
                term: term,
                courseCode: code,
                courseName: name,
                teacher: cellAt(row, iTeacher),
                hours: Double(cellAt(row, iHours)) ?? 0.0,
                credit: Double(cellAt(row, iCredit)) ?? 0.0,
                attr: cellAt(row, iAttr),
                nature: cellAt(row, iNature),
                exemptListen: cellAt(row, iExempt),
                studyType: cellAt(row, iStudy),
                jx0404id: jxId
            ))
        }
        return out
    }

    static func parseJwRoundsHtml(_ html: String) -> [JwSelectRound] {
        let tbl = extractJwTable(html, id: "tbKxkc")
        if tbl.headers.isEmpty { return [] }
        var out: [JwSelectRound] = []
        for (idx, row) in tbl.rows.enumerated() {
            let raw = idx < tbl.rowHtmls.count ? tbl.rowHtmls[idx] : ""
            let rid = regexFirstGroup(#"(?:jx0502zbid\s*=|jrxk\s*\(\s*['"]|comeInXkIndx\s*\(\s*['"])([^'"&)\s]+)"#, in: raw, caseInsensitive: true) ?? ""
            let term = cellAt(row, 0)
            let name = cellAt(row, 1)
            let timeRange = cellAt(row, 2)
            if !rid.isEmpty || !name.isEmpty {
                out.append(JwSelectRound(
                    id: rid.isEmpty ? "round_\(idx)" : rid,
                    term: term,
                    name: name,
                    timeRange: timeRange,
                    enterUrl: rid.isEmpty ? "" : "/jsxsd/xsxk/xsxk_index?jx0502zbid=\(rid)"
                ))
            }
        }
        return out
    }

    static func jwFetchExams(user: String, pwd: String, term: String = "", examType: String = "") async throws -> (terms: [String], selectedTerm: String, items: [JwExamItem]) {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        let qHtml = try await jwAuthedGet("/jsxsd/xsks/xsksap_query", jar: jar)
        let (terms, defTerm) = parseJwSelectOptions(qHtml, name: "xnxqid")
        let useTerm = !term.isEmpty ? term : (!defTerm.isEmpty ? defTerm : (terms.first ?? ""))
        if useTerm.isEmpty { return (terms, "", []) }
        let lHtml = try await jwAuthedPost("/jsxsd/xsks/xsksap_list", params: ["xnxqid": useTerm, "xqlb": examType], jar: jar)
        return (terms, useTerm, parseJwExamsHtml(lHtml))
    }

    static func jwFetchGrades(user: String, pwd: String, term: String = "", showMode: String = "max") async throws -> (terms: [String], items: [JwGradeItem]) {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        let qHtml = try await jwAuthedGet("/jsxsd/kscj/cjcx_query", jar: jar)
        let (terms, _) = parseJwSelectOptions(qHtml, name: "kksj")
        let lHtml = try await jwAuthedPost("/jsxsd/kscj/cjcx_list", params: [
            "kksj": term, "kcxz": "", "kcmc": "", "xsfs": showMode.isEmpty ? "max" : showMode, "sfxsbcxq": "1"
        ], jar: jar)
        return (terms, parseJwGradesHtml(lHtml))
    }

    static func jwFetchSelection(user: String, pwd: String, term: String = "") async throws -> (terms: [String], selectedTerm: String, selectedCourses: [JwSelectedCourse], rounds: [JwSelectRound], statusMsg: String) {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        let qHtml = try await jwAuthedGet("/jsxsd/xkgl/xsxkjgcx", jar: jar)
        let (terms, defTerm) = parseJwSelectOptions(qHtml, name: "xnxqid")
        let useTerm = !term.isEmpty ? term : (!defTerm.isEmpty ? defTerm : (terms.first ?? ""))
        var selectedCourses: [JwSelectedCourse] = []
        if !useTerm.isEmpty {
            let lHtml = try await jwAuthedPost("/jsxsd/xkgl/loadXsxkjgList", params: ["xnxqid": useTerm], jar: jar)
            selectedCourses = parseJwSelectedCoursesHtml(lHtml, term: useTerm)
        }
        let rHtml = try await jwAuthedGet("/jsxsd/xsxk/xklc_list", jar: jar)
        let rounds = parseJwRoundsHtml(rHtml)
        var msg = ""
        if rounds.isEmpty {
            if let idxHtml = try? await jwAuthedGet("/jsxsd/xsxk/xsxk_index", jar: jar), stripHtml(idxHtml).contains("未开放选课") {
                msg = "当前未开放选课（教务系统提示）"
            } else {
                msg = "当前暂无开放的选课 / 退补选轮次"
            }
        }
        return (terms, useTerm, selectedCourses, rounds, msg)
    }

    static func jwEnterRoundDroppable(user: String, pwd: String, roundId: String) async throws -> [JwSelectedCourse] {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        _ = try await jwAuthedGet("/jsxsd/xsxk/xklc_view?jx0502zbid=\(urlEncode(roundId))", jar: jar)
        _ = try await jwAuthedGet("/jsxsd/xsxk/xsxk_index?jx0502zbid=\(urlEncode(roundId))", jar: jar)
        let html = try await jwAuthedGet("/jsxsd/xsxkjg/comeXsxkjg", jar: jar)
        return parseJwSelectedCoursesHtml(html, term: roundId)
    }

    static func jwSearchCandidates(user: String, pwd: String, roundId: String, categoryKey: String, keyword: String) async throws -> [JwCandidateCourse] {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        _ = try await jwAuthedGet("/jsxsd/xsxk/xsxk_index?jx0502zbid=\(urlEncode(roundId))", jar: jar)
        let ep: String = switch categoryKey {
        case "bx": "xsxkBxxk"
        case "gg": "xsxkGgxxkxk"
        case "kzy": "xsxkKzyxk"
        default: "xsxkXxxk"
        }
        let bodyStr = try await jwAuthedPost(
            "/jsxsd/xsxkkc/\(ep)?kcxx=\(urlEncode(keyword.trimmingCharacters(in: .whitespaces)))&skls=&skxq=&skjc=&sfym=false&sfct=false",
            params: ["sEcho": "1", "iDisplayStart": "0", "iDisplayLength": "40"],
            jar: jar
        )
        guard let d = bodyStr.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let arr = root["aaData"] as? [[String: Any]] else { return [] }
        return arr.compactMap { o in
            let id = cleanStr(o["jx0404id"])
            let name = stripHtml(cleanStr(o["kcmc"]))
            if id.isEmpty || name.isEmpty { return nil }
            return JwCandidateCourse(
                jx0404id: id,
                courseCode: cleanStr(o["kch"]),
                courseName: name,
                teacher: stripHtml(cleanStr(o["skls"])),
                credit: (o["xf"] as? NSNumber)?.doubleValue ?? 0.0,
                hours: (o["zxs"] as? NSNumber)?.doubleValue ?? 0.0,
                timeText: stripHtml(cleanStr(o["sksj"])),
                room: stripHtml(cleanStr(o["skdd"])),
                remainCount: (o["syrs"] as? NSNumber)?.intValue ?? 0,
                conflictText: stripHtml(cleanStr(o["ctsm"])),
                categoryKey: categoryKey
            )
        }
    }

    static func jwDropCourse(user: String, pwd: String, roundId: String, jx0404id: String) async throws -> (Bool, String) {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        _ = try await jwAuthedGet("/jsxsd/xsxk/xsxk_index?jx0502zbid=\(urlEncode(roundId))", jar: jar)
        let resp = try await jwAuthedGet("/jsxsd/xsxkjg/xstkOper?jx0404id=\(urlEncode(jx0404id))", jar: jar)
        return parseJwOper(resp, action: "退选")
    }

    static func jwAddCourse(user: String, pwd: String, roundId: String, categoryKey: String, jx0404id: String) async throws -> (Bool, String) {
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: user.trimmingCharacters(in: .whitespaces), pwd: pwd, jar: jar, trace: &trace)
        _ = try await jwAuthedGet("/jsxsd/xsxk/xsxk_index?jx0502zbid=\(urlEncode(roundId))", jar: jar)
        let oper: String = switch categoryKey {
        case "bx": "bxxkOper"
        case "gg": "ggxxkxkOper"
        case "kzy": "kzyxkOper"
        default: "xxxkOper"
        }
        let resp = try await jwAuthedGet("/jsxsd/xsxkkc/\(oper)?jx0404id=\(urlEncode(jx0404id))", jar: jar)
        return parseJwOper(resp, action: "选课")
    }

    private static func parseJwOper(_ resp: String, action: String) -> (Bool, String) {
        if let d = resp.data(using: .utf8),
           let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            let ok = (o["success"] as? Bool) ?? false
            let msg = cleanStr(o["message"])
            return (ok, msg.isEmpty ? (ok ? "\(action)成功" : "\(action)未通过") : msg)
        }
        let plain = stripHtml(resp)
        return (false, plain.isEmpty ? "\(action)响应异常" : plain)
    }

    static func jwSyncAll(
        user: String,
        pwd: String,
        examTerm: String = "",
        examType: String = "",
        gradeTerm: String = "",
        gradeMode: String = "max",
        courseTerm: String = ""
    ) async throws -> JwSyncAllResult {
        let u = user.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, !pwd.isEmpty else { throw BuptClientError.message("请填写教务系统账号和密码") }
        let jar = HostCookieJar()
        var trace: [String] = []
        try await jwLoginToSession(user: u, pwd: pwd, jar: jar, trace: &trace)

        let profile: JwStudentProfile = (try? await jwAuthedGet("/jsxsd/grxx/xsxx", jar: jar)).map { parseJwProfileHtml($0) } ?? JwStudentProfile()

        let exQHtml = try await jwAuthedGet("/jsxsd/xsks/xsksap_query", jar: jar)
        let (exTerms, exDefTerm) = parseJwSelectOptions(exQHtml, name: "xnxqid")
        let useExTerm = !examTerm.isEmpty ? examTerm : (!exDefTerm.isEmpty ? exDefTerm : (exTerms.first ?? ""))
        let exams: [JwExamItem] = useExTerm.isEmpty ? [] : parseJwExamsHtml(
            try await jwAuthedPost("/jsxsd/xsks/xsksap_list", params: ["xnxqid": useExTerm, "xqlb": examType], jar: jar)
        )

        let grQHtml = try await jwAuthedGet("/jsxsd/kscj/cjcx_query", jar: jar)
        let (grTerms, _) = parseJwSelectOptions(grQHtml, name: "kksj")
        let grades = parseJwGradesHtml(
            try await jwAuthedPost("/jsxsd/kscj/cjcx_list", params: [
                "kksj": gradeTerm, "kcxz": "", "kcmc": "", "xsfs": gradeMode.isEmpty ? "max" : gradeMode, "sfxsbcxq": "1"
            ], jar: jar)
        )

        let scQHtml = try await jwAuthedGet("/jsxsd/xkgl/xsxkjgcx", jar: jar)
        let (scTerms, scDefTerm) = parseJwSelectOptions(scQHtml, name: "xnxqid")
        let useScTerm = !courseTerm.isEmpty ? courseTerm : (!scDefTerm.isEmpty ? scDefTerm : (scTerms.first ?? ""))
        let selectedCourses: [JwSelectedCourse] = useScTerm.isEmpty ? [] : parseJwSelectedCoursesHtml(
            try await jwAuthedPost("/jsxsd/xkgl/loadXsxkjgList", params: ["xnxqid": useScTerm], jar: jar),
            term: useScTerm
        )

        let rounds = parseJwRoundsHtml(try await jwAuthedGet("/jsxsd/xsxk/xklc_list", jar: jar))
        var roundMsg = ""
        if rounds.isEmpty {
            if let idxHtml = try? await jwAuthedGet("/jsxsd/xsxk/xsxk_index", jar: jar), stripHtml(idxHtml).contains("未开放选课") {
                roundMsg = "当前未开放选课（教务系统提示）"
            } else {
                roundMsg = "当前暂无开放的选课 / 退补选轮次"
            }
        }

        var mergedTerms: [String] = []
        var seen = Set<String>()
        for t in (exTerms + scTerms + grTerms) where seen.insert(t).inserted {
            mergedTerms.append(t)
        }

        return JwSyncAllResult(
            profile: profile,
            terms: mergedTerms,
            examTerm: useExTerm,
            exams: exams,
            grades: grades,
            courseTerm: useScTerm,
            selectedCourses: selectedCourses,
            rounds: rounds,
            roundStatusMsg: roundMsg
        )
    }
}
