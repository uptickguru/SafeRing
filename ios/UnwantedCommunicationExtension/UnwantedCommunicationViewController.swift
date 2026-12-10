import UIKit
import IdentityLookup
import IdentityLookupUI

/// SMS/Call Reporting UI — Settings → SMS/Call Reporting → HumanAnswer.
/// Delivers full message body + sender to network report destination (user initiated).
final class UnwantedCommunicationViewController: ILClassificationUIExtensionViewController {

    private var pendingRequest: ILClassificationRequest?
    private var selectedAction: ILClassificationAction = .none

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.97, green: 0.965, blue: 0.955, alpha: 1)

        titleLabel.font = .preferredFont(forTextStyle: .title2)
        titleLabel.textColor = UIColor(red: 0.16, green: 0.15, blue: 0.14, alpha: 1)
        titleLabel.numberOfLines = 0
        titleLabel.text = "HumanAnswer"

        detailLabel.font = .preferredFont(forTextStyle: .body)
        detailLabel.textColor = UIColor(red: 0.35, green: 0.34, blue: 0.32, alpha: 1)
        detailLabel.numberOfLines = 0
        detailLabel.text = "Report this communication. The full message can be sent to your protection network."

        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
        ])
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(detailLabel)
        stack.addArrangedSubview(makeButton(title: "Report as junk / scam", action: #selector(tapJunk),
                                            color: UIColor(red: 0.48, green: 0.22, blue: 0.24, alpha: 1)))
        stack.addArrangedSubview(makeButton(title: "Report junk and block sender", action: #selector(tapJunkBlock),
                                            color: UIColor(red: 0.35, green: 0.12, blue: 0.14, alpha: 1)))
        stack.addArrangedSubview(makeButton(title: "Not junk", action: #selector(tapNotJunk),
                                            color: UIColor(red: 0.28, green: 0.40, blue: 0.36, alpha: 1)))
    }

    private func makeButton(title: String, action: Selector, color: UIColor) -> UIButton {
        var cfg = UIButton.Configuration.filled()
        cfg.title = title
        cfg.baseBackgroundColor = color
        cfg.baseForegroundColor = .white
        cfg.cornerStyle = .medium
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        let b = UIButton(configuration: cfg)
        b.addTarget(self, action: action, for: .touchUpInside)
        b.titleLabel?.numberOfLines = 0
        return b
    }

    override func prepare(for request: ILClassificationRequest) {
        pendingRequest = request
        var lines: [String] = []
        if let msg = request as? ILMessageClassificationRequest {
            lines.append("SMS (\(msg.messageCommunications.count))")
            if let first = msg.messageCommunications.first {
                lines.append("From: \(first.sender ?? "unknown")")
                if let body = first.messageBody, !body.isEmpty {
                    let preview = body.count > 160 ? String(body.prefix(160)) + "…" : body
                    lines.append(preview)
                }
            }
        } else if let call = request as? ILCallClassificationRequest {
            lines.append("Call (\(call.callCommunications.count))")
            if let first = call.callCommunications.first {
                lines.append("From: \(first.sender ?? "unknown")")
            }
        } else {
            lines.append("Report this communication")
        }
        detailLabel.text = lines.joined(separator: "\n")
        extensionContext.isReadyForClassificationResponse = false
    }

    override func classificationResponse(for request: ILClassificationRequest) -> ILClassificationResponse {
        let response = ILClassificationResponse(action: selectedAction)
        var info = buildUserInfo(request: request, action: selectedAction)
        response.userInfo = info
        response.userString = "HumanAnswer: \(actionName(selectedAction))"
        persistLocal(info: info, request: request)
        return response
    }

    /// Full payload Apple will POST to NetworkReportDestination (JSON).
    private func buildUserInfo(request: ILClassificationRequest, action: ILClassificationAction) -> [String: Any] {
        var info: [String: Any] = [
            "app": "gmg_shield",
            "action": actionName(action),
            "ts": Date().timeIntervalSince1970,
            "deliver_full_message": true,
        ]
        if let msg = request as? ILMessageClassificationRequest {
            info["kind"] = "sms"
            info["count"] = msg.messageCommunications.count
            var messages: [[String: Any]] = []
            for m in msg.messageCommunications {
                var item: [String: Any] = [:]
                if let s = m.sender {
                    item["sender"] = s
                    let digits = s.filter(\.isNumber)
                    item["sender_digits"] = digits
                    if digits.count >= 4 { item["sender_last4"] = String(digits.suffix(4)) }
                }
                if let body = m.messageBody {
                    item["message_body"] = body
                }
                item["date"] = m.dateReceived.timeIntervalSince1970
                messages.append(item)
            }
            info["messages"] = messages
            if let first = messages.first {
                info["sender"] = first["sender"]
                info["sender_digits"] = first["sender_digits"]
                info["sender_last4"] = first["sender_last4"]
                info["message_body"] = first["message_body"]
            }
        } else if let call = request as? ILCallClassificationRequest {
            info["kind"] = "call"
            info["count"] = call.callCommunications.count
            var calls: [[String: Any]] = []
            for c in call.callCommunications {
                var item: [String: Any] = [:]
                if let s = c.sender {
                    item["sender"] = s
                    let digits = s.filter(\.isNumber)
                    item["sender_digits"] = digits
                    if digits.count >= 4 { item["sender_last4"] = String(digits.suffix(4)) }
                }
                item["date"] = c.dateReceived.timeIntervalSince1970
                calls.append(item)
            }
            info["calls"] = calls
            if let first = calls.first {
                info["sender"] = first["sender"]
                info["sender_digits"] = first["sender_digits"]
                info["sender_last4"] = first["sender_last4"]
            }
        }
        return info
    }

    @objc private func tapJunk() { finish(.reportJunk) }
    @objc private func tapJunkBlock() { finish(.reportJunkAndBlockSender) }
    @objc private func tapNotJunk() { finish(.reportNotJunk) }

    private func finish(_ action: ILClassificationAction) {
        selectedAction = action
        extensionContext.isReadyForClassificationResponse = true
    }

    private func actionName(_ a: ILClassificationAction) -> String {
        switch a {
        case .none: return "none"
        case .reportNotJunk: return "not_junk"
        case .reportJunk: return "junk"
        case .reportJunkAndBlockSender: return "junk_and_block"
        @unknown default: return "unknown"
        }
    }

    private func persistLocal(info: [String: Any], request: ILClassificationRequest) {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.online.db1k.safering.ios"
        ) else { return }
        let url = container.appendingPathComponent("unwanted_reports.jsonl")
        if let data = try? JSONSerialization.data(withJSONObject: info),
           var str = String(data: data, encoding: .utf8) {
            str += "\n"
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                if let d = str.data(using: .utf8) { try? handle.write(contentsOf: d) }
            } else {
                try? str.data(using: .utf8)?.write(to: url, options: .atomic)
            }
        }
        if selectedAction == .reportJunkAndBlockSender,
           let digits = info["sender_digits"] as? String,
           digits.count >= 10 {
            seedBlock(digits: digits, container: container)
        }
    }

    private func seedBlock(digits: String, container: URL) {
        let manualURL = container.appendingPathComponent("call_directory_manual.json")
        var e164 = digits
        if e164.count == 10 { e164 = "1" + e164 }
        var list: [[String: Any]] = []
        if let data = try? Data(contentsOf: manualURL),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            list = arr
        }
        list.removeAll { ($0["phoneDigits"] as? String) == e164 }
        list.append(["phoneDigits": e164, "block": true, "label": "HumanAnswer block"])
        if let out = try? JSONSerialization.data(withJSONObject: list, options: [.prettyPrinted]) {
            try? out.write(to: manualURL, options: .atomic)
        }
    }
}
