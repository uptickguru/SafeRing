import Foundation

/// Ship-week analytics: local print + batch POST to our edge.
/// Android already has Firebase Analytics/Crashlytics.
enum ShieldAnalytics {
    private static let queueKey = "shield_analytics_queue_v1"
    private static let lock = NSLock()
    private static var flushing = false

    static func event(_ name: String, params: [String: Any] = [:]) {
        let payload: [String: Any] = [
            "entry_point": "app/analytics",
            "channel": "app",
            "action": name,
            "direction": "inbound",
            "meta": sanitized(params).merging([
                "app_version": AppConfig.appVersion,
                "build": AppConfig.buildNumber,
                "platform": "ios",
                "model": AppConfig.deviceModel as Any,
                "os": AppConfig.osVersion as Any,
            ]) { _, n in n },
            "client": "gmg-shield-ios/\(AppConfig.buildNumber)",
        ]
        NSLog("[GMG Shield] analytics event=%@ ", name)
        enqueue(payload)
        flushAsync()
    }

    static func comm(
        entryPoint: String,
        channel: String,
        action: String? = nil,
        sender: String? = nil,
        body: String? = nil,
        meta: [String: Any] = [:]
    ) {
        let row: [String: Any] = [
            "entry_point": entryPoint,
            "channel": channel,
            "action": action as Any,
            "sender": sender as Any,
            "body": body as Any,
            "direction": "inbound",
            "client": "gmg-shield-ios/\(AppConfig.buildNumber)",
            "meta": sanitized(meta).merging([
                "app_version": AppConfig.appVersion,
                "build": AppConfig.buildNumber,
                "platform": "ios",
            ]) { _, n in n },
        ]
        enqueue(row)
        flushAsync()
    }

    private static func sanitized(_ params: [String: Any]) -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in params {
            let key = k.lowercased()
            if key.contains("password") || key.contains("token") || key.contains("secret") { continue }
            if let s = v as? String, s.count > 2000 {
                out[k] = String(s.prefix(2000))
            } else if v is String || v is NSNumber || v is Bool {
                out[k] = v
            } else if v is NSNull {
                continue
            } else {
                out[k] = String(describing: v)
            }
        }
        return out
    }

    private static func enqueue(_ row: [String: Any]) {
        lock.lock()
        defer { lock.unlock() }
        var q = loadQueue()
        q.append(row)
        if q.count > 200 { q = Array(q.suffix(200)) }
        saveQueue(q)
    }

    private static func loadQueue() -> [[String: Any]] {
        guard let data = UserDefaults.standard.data(forKey: queueKey),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr
    }

    private static func saveQueue(_ q: [[String: Any]]) {
        if let data = try? JSONSerialization.data(withJSONObject: q) {
            UserDefaults.standard.set(data, forKey: queueKey)
        }
    }

    static func flushAsync() {
        DispatchQueue.global(qos: .utility).async { flush() }
    }

    static func flush() {
        lock.lock()
        if flushing { lock.unlock(); return }
        let batch = loadQueue()
        if batch.isEmpty { lock.unlock(); return }
        flushing = true
        lock.unlock()

        var req = URLRequest(url: AppConfig.deviceCommsURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("gmg-shield-ios/\(AppConfig.buildNumber)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = AppConfig.requestTimeout
        let body: [String: Any] = ["events": batch, "platform": "ios", "build": AppConfig.buildNumber]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        URLSession.shared.dataTask(with: req) { _, resp, err in
            defer {
                lock.lock(); flushing = false; lock.unlock()
            }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
            if err == nil, (200..<300).contains(code) {
                lock.lock()
                saveQueue([])
                lock.unlock()
                NSLog("[GMG Shield] analytics flush ok count=%d", batch.count)
            } else {
                NSLog("[GMG Shield] analytics flush fail code=%d", code)
            }
        }.resume()
    }
}
