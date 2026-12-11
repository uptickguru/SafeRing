import SwiftUI
import Contacts
import ContactsUI

struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (String, String) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey, CNContactGivenNameKey, CNContactFamilyNameKey]
        return picker
    }

    func updateUIViewController(_ uiViewController: CNContactPickerViewController, context: Context) {}

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (String, String) -> Void
        let onCancel: () -> Void

        init(onPick: @escaping (String, String) -> Void, onCancel: @escaping () -> Void) {
            self.onPick = onPick
            self.onCancel = onCancel
        }

        func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
            onCancel()
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = [contact.givenName, contact.familyName]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let number = contact.phoneNumbers.first?.value.stringValue ?? ""
            onPick(name, number)
        }
    }
}

/// Typed number always works — a contact is never required. This only asks
/// "Do you mean {name}?" when the typed digits match a device contact.
/// The user can keep their own name (e.g. "Dude"); digits never change.
enum ContactMatch {
    static func lookupName(forNumber raw: String) async -> String? {
        let digits = raw.filter(\.isNumber)
        guard digits.count >= 10 else { return nil }
        let store = CNContactStore()
        let granted = await withCheckedContinuation { cont in
            store.requestAccess(for: .contacts) { ok, _ in cont.resume(returning: ok) }
        }
        guard granted else { return nil }
        let phone = CNPhoneNumber(stringValue: raw)
        let predicate = CNContact.predicateForContacts(matching: phone)
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey] as [CNKeyDescriptor]
        guard let matches = try? store.unifiedContacts(matching: predicate, keysToFetch: keys),
              let first = matches.first else { return nil }
        let name = [first.givenName, first.familyName].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? (first.nickname.isEmpty ? nil : first.nickname) : name
    }
}

struct ContactMatchPrompt: View {
    @ObservedObject var household: HouseholdStore
    @State private var matchName: String?
    @State private var checkedNoMatch = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button("Check Contacts for this number") {
                Task {
                    let found = await ContactMatch.lookupName(forNumber: household.trustedContactNumber)
                    if let found,
                       found.lowercased() != household.trustedContactName.trimmingCharacters(in: .whitespaces).lowercased() {
                        matchName = found
                    } else {
                        checkedNoMatch = true
                    }
                }
            }
            .font(.body.weight(.semibold))
            if checkedNoMatch {
                Text("No different contact name found. Your typed name and number work as-is.")
                    .font(.body)
            }
        }
        .alert("Do you mean \(matchName ?? "")?",
               isPresented: Binding(get: { matchName != nil }, set: { if !$0 { matchName = nil } })) {
            Button("Use \(matchName ?? "")") {
                if let matchName { household.trustedContactName = matchName }
                matchName = nil
            }
            Button("Keep \(household.trustedContactName.isEmpty ? "my name" : household.trustedContactName)", role: .cancel) {
                matchName = nil
            }
        } message: {
            Text("That number is in Contacts as \(matchName ?? ""). The number stays the same either way — only the name shown changes.")
        }
    }
}
