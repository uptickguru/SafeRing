import Foundation
import CallKit

/// CallKit Call Directory extension for ScammedNot.
///
/// Reads real E.164 digit entries written by the containing app to the
/// shared app-group file `call_directory_numbers.json`.
/// CallKit requires blocking and identification entries in ascending
/// numeric order, with no duplicates.
final class CallDirectoryHandler: CXCallDirectoryProvider {

    private struct Entry: Codable {
        var phoneDigits: String
        var block: Bool
        var label: String
    }

    override func beginRequest(with context: CXCallDirectoryExtensionContext) {
        context.delegate = self

        let entries = loadEntries()
        var byNumber: [CXCallDirectoryPhoneNumber: Entry] = [:]

        for entry in entries {
            guard let number = Self.phoneNumber(from: entry.phoneDigits) else { continue }
            if let existing = byNumber[number] {
                byNumber[number] = Entry(
                    phoneDigits: entry.phoneDigits,
                    block: existing.block || entry.block,
                    label: entry.label.isEmpty ? existing.label : entry.label
                )
            } else {
                byNumber[number] = entry
            }
        }

        let sorted = byNumber.sorted { $0.key < $1.key }
        var blockedCount = 0
        var identifiedCount = 0

        for (number, entry) in sorted where entry.block {
            context.addBlockingEntry(withNextSequentialPhoneNumber: number)
            blockedCount += 1
        }

        for (number, entry) in sorted where !entry.block {
            let label = entry.label.trimmingCharacters(in: .whitespacesAndNewlines)
            context.addIdentificationEntry(
                withNextSequentialPhoneNumber: number,
                label: label.isEmpty ? "ScammedNot" : label
            )
            identifiedCount += 1
        }

        NSLog("[ScammedNot] CallDirectory: \(blockedCount) blocked, \(identifiedCount) identified")
        context.completeRequest()
    }

    private func loadEntries() -> [Entry] {
        let groupID = "group.online.db1k.safering.ios"
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: groupID
        ) else {
            NSLog("[ScammedNot] CallDirectory: app group container unavailable")
            return []
        }

        let fileURL = container.appendingPathComponent("call_directory_numbers.json")
        guard let data = try? Data(contentsOf: fileURL),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else {
            return []
        }
        return entries
    }

    private static func phoneNumber(from raw: String) -> CXCallDirectoryPhoneNumber? {
        var digits = raw.filter(\.isNumber)
        if digits.count == 10 { digits = "1" + digits }
        guard digits.count >= 8,
              digits.count <= 15,
              digits.first != "0",
              let number = CXCallDirectoryPhoneNumber(digits),
              number > 0 else {
            return nil
        }
        return number
    }
}

extension CallDirectoryHandler: CXCallDirectoryExtensionContextDelegate {
    func requestFailed(for context: CXCallDirectoryExtensionContext, withError error: Error) {
        NSLog("[ScammedNot] CallDirectory context failed: \(error.localizedDescription)")
    }
}
