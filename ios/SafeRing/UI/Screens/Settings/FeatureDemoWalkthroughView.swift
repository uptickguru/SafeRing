import SwiftUI

/// In-app demo: what each HumanAnswer feature watches and how to use it (senior-friendly).
struct FeatureDemoWalkthroughView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    private let pages: [DemoPage] = [
        DemoPage(
            title: "What Shield watches",
            icon: "shield.lefthalf.filled",
            body: "HumanAnswer watches for scams on this phone — junk texts, bad callers, and moments when you ask for help. It does not replace the Phone app while it is ringing.",
            howTo: "Open the app once after every update so lists refresh."
        ),
        DemoPage(
            title: "Text Message Filter",
            icon: "message.badge.filled.fill",
            body: "Checks unknown SMS for block list, allow list, and scam keywords (gift cards, IRS, wire transfer, remote access…). Suspicious texts go to Junk — not a full inbox copy to the cloud.",
            howTo: "Settings → Apps → Messages → Unknown & Spam → Filter Unknown Senders ON → HumanAnswer."
        ),
        DemoPage(
            title: "Call Blocking & Labels",
            icon: "phone.down.circles.fill",
            body: "Feeds Apple a list of real phone numbers to block or label. Numbers come from reports, manual adds, and your block list — never fake hash-IDs.",
            howTo: "Settings → Phone → Call Blocking & Identification → HumanAnswer ON. Open HumanAnswer once after changing the list."
        ),
        DemoPage(
            title: "SMS/Call Reporting",
            icon: "exclamationmark.bubble.fill",
            body: "When you report a call or text (same list as Hiya/Savi), Shield can send the full message to your protection network and optionally block the sender.",
            howTo: "Settings → Phone → SMS/Call Reporting → HumanAnswer. Then use Report on a junk thread."
        ),
        DemoPage(
            title: "After a call check-in",
            icon: "heart.text.square.fill",
            body: "After a connected call lasting about 8+ seconds ends, Shield can ask if you are OK — a quiet family tripwire, not a mid-ring popup.",
            howTo: "Keep notifications allowed for HumanAnswer. Answer the sheet if something felt wrong."
        ),
        DemoPage(
            title: "HELP & Call person",
            icon: "sos.circle.fill",
            body: "Giant HELP reaches your trusted person by SMS. Call dials their real phone number (works for Android family) — not FaceTime-only.",
            howTo: "Set your person in onboarding or Settings. Tap HELP or Call on the home screen."
        ),
        DemoPage(
            title: "SafeCall trunk (family code)",
            icon: "lock.shield.fill",
            body: "Unknown callers can be steered to a monitored number with a one-time family code — human approve first, then bridge. Scammer hangs up is the win.",
            howTo: "Trusted contact Approves in the app when alerted. Caller dials the Shield number and enters the code."
        ),
        DemoPage(
            title: "Print this for the fridge",
            icon: "printer.fill",
            body: "A small card lists what is watched and the three Settings toggles. Print it for grandma or the caregiver drawer.",
            howTo: "Settings → Print protection card → Print or Share PDF."
        ),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { i, p in
                        demoPage(p).tag(i).padding()
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                HStack(spacing: 12) {
                    if page > 0 {
                        Button("Back") { withAnimation { page -= 1 } }
                            .buttonStyle(.bordered)
                    }
                    Spacer()
                    if page < pages.count - 1 {
                        Button("Next") { withAnimation { page += 1 } }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.16, green: 0.15, blue: 0.14))
                    } else {
                        Button("Done") { dismiss() }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.28, green: 0.40, blue: 0.36))
                    }
                }
                .padding()
            }
            .background(Color(red: 0.97, green: 0.965, blue: 0.955))
            .navigationTitle("Feature demo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func demoPage(_ p: DemoPage) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: p.icon)
                .font(.system(size: 40))
                .foregroundStyle(Color(red: 0.62, green: 0.52, blue: 0.34))
            Text(p.title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color(red: 0.16, green: 0.15, blue: 0.14))
            Text(p.body)
                .font(.body)
                .foregroundStyle(Color(red: 0.25, green: 0.24, blue: 0.22))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 6) {
                Text("How to use")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(red: 0.48, green: 0.22, blue: 0.24))
                Text(p.howTo)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.7)))
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct DemoPage {
    let title: String
    let icon: String
    let body: String
    let howTo: String
}
