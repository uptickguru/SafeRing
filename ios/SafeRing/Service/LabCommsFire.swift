import Foundation

/// DEBUG/lab: fire every edge payload Shield should throw.
/// Launch arg: -uitest-fire-comms
enum LabCommsFire {
    private static let edge = AppConfig.defaultBaseURL

    static func runAllIfRequested() {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-uitest-fire-comms") else { return }
        DispatchQueue.global(qos: .userInitiated).async { runAll() }
    }

    static func runAll() {
        var notes: [String] = []
        func note(_ s: String) {
            NSLog("[LabCommsFire] %@", s)
            notes.append(s)
        }

        note(postComms(entry: "app/analytics", channel: "app", action: "app_launch"))
        note(postComms(entry: "app/analytics", channel: "app", action: "app_active"))

        for (action, num) in [
            ("silenced", "+15557001001"),
            ("trusted", "+12147087808"),
            ("contact", "+15557001002"),
            ("allowed", "+15557001003"),
        ] {
            note(postComms(
                entry: "call-screening",
                channel: "voice",
                action: action,
                sender: num,
                meta: ["silenced": action == "silenced", "lab": true, "platform": "ios"]
            ))
        }

        for a in ["ok", "help", "call_person"] {
            note(postComms(
                entry: "after-call",
                channel: "voice",
                action: a,
                meta: ["duration_s": 42, "lab": true]
            ))
        }

        note(postComms(
            entry: "sms-intake",
            channel: "sms",
            action: "keyword_hit",
            sender: "+15557002001",
            body: "LAB: Your IRS refund needs gift cards. Call now.",
            meta: ["lab": true]
        ))

        note(postJSON(path: "/v1/message-filter", body: [
            "sender": "+15557002002",
            "body": "LAB filter path gift card wire transfer",
            "action": "junk",
            "lab": true
        ]))

        note(postJSON(path: "/v1/unwanted-report", body: [
            "source": "ios_lab",
            "app": "gmg_shield",
            "action": "junk",
            "kind": "sms",
            "sender": "+15557002003",
            "sender_digits": "15557002003",
            "message_body": "LAB unwanted full message gift card",
            "lab": true
        ]))

        note(postJSON(path: "/v1/exceptional-capture", body: [
            "sender": "+15557002004",
            "channel": "sms",
            "notes": "LAB exceptional OSINT capture",
            "message_body": "LAB sister flagged this number",
            "lab": true
        ]))

        note(postJSON(path: "/v1/event", body: [
            "platform": "ios",
            "action": "warn",
            "event_type": "call",
            "hash_prefix": "labdead01",
            "risk_score": 0.7,
            "lab": true
        ]))

        note(postJSON(path: "/v1/call", body: [
            "action": "block",
            "channel": "voice",
            "sender": "+15557003001",
            "lab": true
        ]))

        note(get(path: "/v1/safecall/status"))
        note(postJSON(path: "/v1/safecall/approve", body: [:]))
        note(postJSON(path: "/v1/safecall/hangup", body: [:]))
        note(postComms(entry: "app/safecall", channel: "voice", action: "status", meta: ["lab": true]))
        note(postComms(entry: "app/safecall", channel: "voice", action: "approve", meta: ["lab": true]))
        note(postComms(entry: "app/safecall", channel: "voice", action: "drop", meta: ["lab": true]))

        for a in [
            "protect_start", "protect_stop", "print_card_open", "feature_demo_open",
            "falls_tips_open", "help_sms", "help_call", "after_call_prompt_shown"
        ] {
            note(postComms(entry: "app/analytics", channel: "app", action: a, meta: ["lab": true]))
        }

        note("LAB_FIRE_DONE count=\(notes.count)")
    }

    private static func baseMeta() -> [String: Any] {
        [
            "platform": "ios",
            "model": AppConfig.deviceModel as Any,
            "os": AppConfig.osVersion as Any,
            "app_version": AppConfig.appVersion,
            "build": AppConfig.buildNumber,
            "lab": true,
            "lab_run": "sim-fire-comms"
        ]
    }

    private static func postComms(
        entry: String,
        channel: String,
        action: String,
        sender: String? = nil,
        body: String? = nil,
        meta: [String: Any] = [:]
    ) -> String {
        var row: [String: Any] = [
            "entry_point": entry,
            "channel": channel,
            "action": action,
            "direction": "inbound",
            "client": "gmg-shield-ios-lab/\(AppConfig.buildNumber)",
            "meta": baseMeta().merging(meta) { _, n in n }
        ]
        if let sender { row["sender"] = sender }
        if let body { row["body"] = body }
        let payload: [String: Any] = ["events": [row], "platform": "ios"]
        return postJSON(path: "/v1/device-comms", body: payload)
    }

    private static func postJSON(path: String, body: [String: Any]) -> String {
        guard let url = URL(string: edge + path) else { return "\(path)=badurl" }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("gmg-shield-ios-lab/\(AppConfig.buildNumber)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let sem = DispatchSemaphore(value: 0)
        var out = "\(path)=err"
        URLSession.shared.dataTask(with: req) { data, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
            let snippet = data.flatMap { String(data: $0, encoding: .utf8) }?.prefix(120) ?? ""
            out = "\(path)=\(code) \(snippet)"
            if let err { out += " err=\(err.localizedDescription)" }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 25)
        return out
    }

    private static func get(path: String) -> String {
        guard let url = URL(string: edge + path) else { return "\(path)=badurl" }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("gmg-shield-ios-lab/\(AppConfig.buildNumber)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        let sem = DispatchSemaphore(value: 0)
        var out = "\(path)=err"
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
            let snippet = data.flatMap { String(data: $0, encoding: .utf8) }?.prefix(120) ?? ""
            out = "\(path)=\(code) \(snippet)"
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 25)
        return out
    }
}
