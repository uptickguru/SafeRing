import SwiftUI

/// Trusted-contact shell home — no Protect Call (iOS cannot tap live cellular audio).
struct CaretakerHomeView: View {
    @ObservedObject private var household = HouseholdStore.shared
    @ObservedObject private var mode = AppModeStore.shared
    private let signaler = HelpSignaler()

    @State private var localError: String?

    private var person: String {
        let n = household.trustedContactName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "them" : n
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                Text("You are the backup for \(person). Alerts and approve/deny live here — not live call listening.")
                    .font(.body)
                    .foregroundStyle(SR.mute)
                    .fixedSize(horizontal: false, vertical: true)

                ElegantPrimary(
                    title: "Call \(person)",
                    icon: "phone.fill",
                    top: SR.go,
                    height: 56,
                    titleSize: 17
                ) {
                    do { try signaler.openPhone() }
                    catch { localError = error.localizedDescription }
                }

                ElegantPrimary(
                    title: "Message \(person)",
                    icon: "message.fill",
                    top: SR.caution,
                    height: 56,
                    titleSize: 17
                ) {
                    do { try signaler.prepareSMS(reason: .verify) }
                    catch { localError = error.localizedDescription }
                }

                Text("Switch to Personal or Just me in Settings if this is their everyday phone.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let localError {
                    Text(localError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(20)
        }
        .background(SR.canvas.ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("HumanAnswer")
                    .font(SR.font(11, .semibold))
                    .tracking(3.0)
                    .foregroundStyle(SR.gold)
                Text("Trusted contact")
                    .font(SR.font(24, .regular))
                    .foregroundStyle(SR.ink)
            }
            Spacer()
            StatusPill(text: household.isConfigured ? "Linked · \(person)" : "Needs setup", ok: household.isConfigured)
        }
    }
}
