import SwiftUI

/// People list for Trusted contact — free = one trusted contact only.
struct CaretakerPeopleView: View {
    @ObservedObject private var household = HouseholdStore.shared
    @ObservedObject private var mode = AppModeStore.shared

    var body: some View {
        List {
            Section {
                LabeledContent("This phone role", value: "Trusted contact")
                LabeledContent("Plan", value: mode.plan.title)
                LabeledContent("Trusted slots", value: "\(mode.maxTrustedContacts) on \(mode.plan.title)")
            } header: {
                Text("Household")
            } footer: {
                Text(mode.isFree
                     ? "Free includes one trusted contact."
                     : "Free includes one trusted contact.")
            }

            Section {
                TextField("Their name (on their phone)", text: $household.ownerDisplayName)
                TextField("Trusted person name", text: $household.trustedContactName)
                TextField("Trusted person number", text: $household.trustedContactNumber)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
            } header: {
                Text("People (1 on Free)")
            } footer: {
                Text("Numbers stay on this device. HELP and alerts go only to this person on Free.")
            }
        }
        .navigationTitle("People")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(SR.canvas.ignoresSafeArea())
    }
}
