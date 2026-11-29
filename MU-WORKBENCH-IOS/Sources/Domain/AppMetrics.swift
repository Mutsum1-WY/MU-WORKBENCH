import Foundation

enum AppMetrics {
    static let pingURL = "https://59.110.42.2/api/workbench/ping"

    private static var lastCheckedDay = ""
    private static var lastCheckedVersion = ""
    private static var inFlight = false
    private static let lock = NSLock()

    static func ping(versionName: String) {
        let today = TodoEngine.todayKey()
        let ver = versionName.trimmingCharacters(in: .whitespacesAndNewlines)

        lock.lock()
        if lastCheckedDay == today && (ver.isEmpty || lastCheckedVersion == ver) {
            lock.unlock()
            return
        }
        if inFlight {
            lock.unlock()
            return
        }
        inFlight = true
        lock.unlock()

        Task.detached(priority: .utility) {
            defer {
                lock.lock()
                inFlight = false
                lock.unlock()
            }
            let defaults = UserDefaults.standard
            var installId = defaults.string(forKey: "mu_metrics_install_id") ?? ""
            if installId.isEmpty {
                installId = UUID().uuidString
                defaults.set(installId, forKey: "mu_metrics_install_id")
            }
            let prevDay = defaults.string(forKey: "mu_metrics_last_day")
            let prevVer = defaults.string(forKey: "mu_metrics_last_ver")
            guard prevDay != today || (!ver.isEmpty && prevVer != ver) else {
                lock.lock()
                lastCheckedDay = today
                lastCheckedVersion = ver
                lock.unlock()
                return
            }

            let payload: [String: String] = ["install_id": installId, "version": ver]
            guard let body = try? JSONSerialization.data(withJSONObject: payload),
                  let url = URL(string: pingURL) else { return }
            var req = URLRequest(url: url, timeoutInterval: 6)
            req.httpMethod = "POST"
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.httpBody = body
            if let (_, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                defaults.set(today, forKey: "mu_metrics_last_day")
                defaults.set(ver, forKey: "mu_metrics_last_ver")
                lock.lock()
                lastCheckedDay = today
                lastCheckedVersion = ver
                lock.unlock()
            }
        }
    }
}
