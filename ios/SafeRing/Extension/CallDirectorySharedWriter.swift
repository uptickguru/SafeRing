import Foundation

/// Writes Call Directory entries for CallKit (App Group).
/// CallKit requires real E.164 digit strings — never hashes.
enum CallDirectorySharedWriter {
    static let groupID = "group.online.db1k.safering.ios"
    static let fileName = "call_directory_numbers.json"
    static let metaName = "call_directory_meta.json"

    struct Entry: Codable, Equatable {
        var phoneDigits: String
        var block: Bool
        var label: String
    }

    struct Meta: Codable {
        var count: Int
        var updatedAt: TimeInterval
        var sources: String
    }

    /// Normalize to digits-only E.164-ish (US 10-digit → 1+).
    static func digitsOnly(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var d = trimmed.filter(\.isNumber)
        if d.count == 10 { d = "1" + d }
        guard d.count >= 8, d.count <= 15, d.first != "0" else { return nil }
        return d
    }

    static func containerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }

    static func write(entries: [Entry]) -> Int {
        guard let container = containerURL() else {
            Logger.shared.warning("CallDirectory: no app group container", category: .extension)
            return 0
        }
        var map: [String: Entry] = [:]
        for e in entries {
            guard let d = digitsOnly(e.phoneDigits) else { continue }
            var item = e
            item.phoneDigits = d
            if let existing = map[d] {
                map[d] = Entry(
                    phoneDigits: d,
                    block: existing.block || item.block,
                    label: item.label.isEmpty ? existing.label : item.label
                )
            } else {
                map[d] = item
            }
        }
        let list = map.values.sorted { $0.phoneDigits < $1.phoneDigits }
        let url = container.appendingPathComponent(fileName)
        let metaURL = container.appendingPathComponent(metaName)
        do {
            let data = try JSONEncoder().encode(list)
            try data.write(to: url, options: [.atomic])
            let meta = Meta(count: list.count, updatedAt: Date().timeIntervalSince1970, sources: "app")
            try JSONEncoder().encode(meta).write(to: metaURL, options: [.atomic])
            Logger.shared.info("CallDirectory: wrote \(list.count) numbers to app group", category: .extension)
            return list.count
        } catch {
            Logger.shared.error("CallDirectory write failed: \(error.localizedDescription)", category: .extension)
            return 0
        }
    }

    static func readCount() -> Int {
        guard let container = containerURL() else { return 0 }
        let url = container.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Entry].self, from: data) else { return 0 }
        return list.count
    }

    static func readEntries() -> [Entry] {
        guard let container = containerURL() else { return [] }
        let url = container.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return list
    }

    /// Manual numbers the user (or Settings test) adds — stored in app group.
    static let manualFile = "call_directory_manual.json"

    static func loadManual() -> [Entry] {
        guard let container = containerURL() else { return [] }
        let url = container.appendingPathComponent(manualFile)
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return list
    }

    static func saveManual(_ entries: [Entry]) {
        guard let container = containerURL() else { return }
        let cleaned = entries.compactMap { e -> Entry? in
            guard let d = digitsOnly(e.phoneDigits) else { return nil }
            return Entry(phoneDigits: d, block: e.block, label: e.label)
        }
        let url = container.appendingPathComponent(manualFile)
        try? JSONEncoder().encode(cleaned).write(to: url, options: [.atomic])
    }

    static func addManual(phone: String, block: Bool, label: String) -> Bool {
        guard let d = digitsOnly(phone) else { return false }
        var list = loadManual()
        list.removeAll { $0.phoneDigits == d }
        list.append(Entry(phoneDigits: d, block: block, label: label))
        saveManual(list)
        _ = syncFromAppStores()
        return true
    }

    /// Seed a few well-known *fiction* 555 numbers for pipeline proof (identify only).
    /// These won't affect real people. User can replace with a real test phone.
    static func seedDemoList() -> Int {
        let demo = [
            Entry(phoneDigits: "15555550100", block: false, label: "HumanAnswer"),
            Entry(phoneDigits: "15555550101", block: true, label: "HumanAnswer block"),
            Entry(phoneDigits: "15555550102", block: false, label: "HumanAnswer"),
        ]
        var manual = loadManual()
        for d in demo {
            if !manual.contains(where: { $0.phoneDigits == d.phoneDigits }) {
                manual.append(d)
            }
        }
        saveManual(manual)
        return syncFromAppStores()
    }

    @discardableResult
    static func syncFromAppStores() -> Int {
        var entries: [Entry] = []
        entries.append(contentsOf: loadManual())
        for s in FilterRulesStore.shared.blockedSenders {
            if let d = digitsOnly(s) {
                entries.append(Entry(phoneDigits: d, block: true, label: "HumanAnswer block"))
            }
        }
        return write(entries: entries)
    }
}
