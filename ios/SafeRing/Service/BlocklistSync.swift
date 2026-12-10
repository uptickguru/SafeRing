import Foundation

/// Pulls fleet blocklist + keywords from Caruso and applies to Call Directory + filter rules.
/// Also flushes Message Filter decision queue to device-comms.
enum BlocklistSync {
    private static let edge = AppConfig.defaultBaseURL
    private static let groupID = AppConfig.appGroupIdentifier
    private static let queueFile = "mf_report_queue.jsonl"

    static func runOnLaunch() {
        DispatchQueue.global(qos: .utility).async {
            flushMessageFilterQueue()
            pullAndApply()
        }
    }

    static func pullAndApply() {
        guard let url = URL(string: edge + "/v1/blocklist") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("gmg-shield-ios/\(AppConfig.buildNumber)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        let sem = DispatchSemaphore(value: 0)
        var payload: [String: Any]?
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            defer { sem.signal() }
            guard let data,
                  let code = (resp as? HTTPURLResponse)?.statusCode,
                  (200..<300).contains(code),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { return }
            payload = obj
        }.resume()
        _ = sem.wait(timeout: .now() + 25)
        guard let obj = payload else {
            ShieldAnalytics.event("blocklist_sync_fail")
            return
        }
        let numbers = (obj["numbers"] as? [String]) ?? []
        let keywords = (obj["keywords"] as? [String]) ?? []

        DispatchQueue.main.async {
            // Keywords → filter store
            if !keywords.isEmpty {
                FilterRulesStore.shared.mergeServerKeywords(keywords)
            }
            // Numbers → block senders + Call Directory
            var entries: [CallDirectorySharedWriter.Entry] = CallDirectorySharedWriter.loadManual()
            for n in numbers {
                if let d = CallDirectorySharedWriter.digitsOnly(n) {
                    FilterRulesStore.shared.addBlockedSender("+" + d)
                    entries.append(.init(phoneDigits: d, block: true, label: "HumanAnswer block"))
                }
            }
            let count = CallDirectorySharedWriter.write(entries: entries + CallDirectorySharedWriter.readEntries())
            // Prefer merge via syncFromAppStores after blocked senders updated
            let n = CallDirectorySharedWriter.syncFromAppStores()
            Task { try? await CallDirectoryManager.shared.reloadExtension() }
            ShieldAnalytics.event("blocklist_sync_ok", params: [
                "numbers": numbers.count,
                "keywords": keywords.count,
                "call_directory": n,
                "written": count
            ])
            ShieldAnalytics.comm(
                entryPoint: "blocklist/sync",
                channel: "app",
                action: "pull",
                meta: ["numbers": numbers.count, "keywords": keywords.count, "cd": n]
            )
            ShieldAnalytics.flushAsync()
        }
    }

    /// Message Filter extension appends JSON lines here; main app uploads.
    static func enqueueFromExtension(sender: String, action: String, reason: String, body: String?) {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else { return }
        let url = container.appendingPathComponent(queueFile)
        var row: [String: Any] = [
            "entry_point": "message-filter",
            "channel": "sms",
            "action": action,
            "sender": sender,
            "direction": "inbound",
            "client": "gmg-shield-ios-mf/\(AppConfig.buildNumber)",
            "meta": ["reason": reason, "platform": "ios", "queued": true]
        ]
        if let body, !body.isEmpty {
            row["body"] = String(body.prefix(4000))
        }
        guard let data = try? JSONSerialization.data(withJSONObject: row),
              var line = String(data: data, encoding: .utf8) else { return }
        line += "\n"
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        if let d = line.data(using: .utf8) {
            try? handle.write(contentsOf: d)
        }
    }

    static func flushMessageFilterQueue() {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else { return }
        let url = container.appendingPathComponent(queueFile)
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        var events: [[String: Any]] = []
        for line in text.split(separator: "\n") {
            if let d = line.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                events.append(obj)
            }
        }
        guard !events.isEmpty else { return }
        // batch post
        guard let postURL = URL(string: edge + "/v1/device-comms") else { return }
        var req = URLRequest(url: postURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("gmg-shield-ios/\(AppConfig.buildNumber)", forHTTPHeaderField: "User-Agent")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "events": events,
            "platform": "ios",
            "source": "mf_queue_flush"
        ])
        let sem = DispatchSemaphore(value: 0)
        var ok = false
        URLSession.shared.dataTask(with: req) { _, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
            ok = (200..<300).contains(code)
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 25)
        if ok {
            try? FileManager.default.removeItem(at: url)
            NSLog("[BlocklistSync] flushed %d MF decisions", events.count)
        }
    }
}
