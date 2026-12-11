import SwiftUI
import UIKit
import AVFoundation

/// Settings — five plain groups (build 202 regroup).
/// My trusted person / Family password / Protection switches / Learn / About.
/// Senior law: labels ≥17pt, rows ≥56pt, plain kitchen-table words,
/// sending/destructive actions name the person + digits.
/// Subscription stays OFF and invisible — no price on this phone.
struct SettingsView: View {

    @AppStorage("protectionEnabled") private var protectionEnabled = true
    @AppStorage("smsScanningEnabled") private var smsScanningEnabled = true
    @AppStorage("autoBlockScam") private var autoBlockScam = true
    @AppStorage("showSmsBody") private var showSmsBody = false
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true

    @ObservedObject private var household = HouseholdStore.shared
    @State private var newPassword = ""
    @State private var showContacts = false
    @State private var showWalkthrough = false
    @State private var showJunkExplainer = false
    @State private var showKeywordEditor = false
    @State private var showExceptionalReport = false
    @State private var showMoreProtection = false
    @State private var showResetConfirmation = false
    @State private var callDirectoryStatus = "Checking..."

    private var personName: String {
        household.trustedContactName.isEmpty ? "your person" : household.trustedContactName
    }
    private var hasTrustedNumber: Bool {
        household.trustedContactNumber.filter(\.isNumber).count >= 10
    }

    var body: some View {
        List {
            trustedPersonSection
            familyPasswordSection
            protectionSection
            learnSection
            aboutSection
        }
        .listStyle(.insetGrouped)
        .background(Color("appBackground"))
        .navigationTitle("Settings")
        .task { await checkExtensionStatus() }
        .alert("Start over?", isPresented: $showResetConfirmation) {
            Button("Keep everything", role: .cancel) { }
            Button("Clear \(personName) (\(household.displayNumber)) and start over", role: .destructive) {
                resetApp()
            }
        } message: {
            Text("This clears \(personName) at \(household.displayNumber), your family password, and your settings on this phone. You will see the welcome setup again right away.")
        }
        .sheet(isPresented: $showContacts) {
            ContactPicker(
                onPick: { name, number in
                    household.saveTrustedContact(name: name, number: number)
                    showContacts = false
                },
                onCancel: { showContacts = false }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showWalkthrough) { ScammedNotWalkthroughView() }
        .sheet(isPresented: $showJunkExplainer) { JunkDrawerExplainerView() }
        .sheet(isPresented: $showKeywordEditor) { KeywordEditorView() }
        .sheet(isPresented: $showExceptionalReport) { ExceptionalReportView() }
    }

    // MARK: - 1. My trusted person

    private var trustedPersonSection: some View {
        Section {
            Button("Pick trusted person from Contacts (easiest)") { showContacts = true }
                .font(.bodyTextEmphasized)
                .frame(minHeight: 56)
            Text("Or type them in — a contact is not required. Read the number out loud: names can fool you, digits don't lie.")
                .font(.bodyText)
            labeledField("Your name", text: $household.ownerDisplayName)
            labeledField("Trusted person name", text: $household.trustedContactName)
            VStack(alignment: .leading, spacing: 6) {
                Text("Trusted person number").font(.bodyTextEmphasized)
                // No AutoFill: it offers the owner's own number (HELP texted self).
                TextField("Trusted person number", text: $household.trustedContactNumber)
                    .accessibilityIdentifier("trustedNumberField")
                    .keyboardType(.phonePad)
                    .font(.title3.weight(.semibold))
                    .frame(minHeight: 56)
            }
            if hasTrustedNumber {
                if household.needsTrustedConfirmation {
                    Text("Not confirmed yet: HELP texts would go to \(personName) at \(household.displayNumber). Check this is THEIR number, not yours, then confirm.")
                        .font(.bodyTextEmphasized)
                        .accessibilityValue(household.helpRecipients.joined(separator: ","))
                    Button("Confirm \(household.displayNumber) is \(personName)'s number") {
                        household.confirmTrustedContact()
                    }
                    .font(.bodyTextEmphasized)
                    .frame(minHeight: 56)
                } else {
                    Text("Saved. HELP texts go to \(personName) at \(household.displayNumber).")
                        .font(.bodyTextEmphasized)
                        .accessibilityValue(household.helpRecipients.joined(separator: ","))
                        .frame(minHeight: 56)
                }
                ContactMatchPrompt(household: household)
            }
            Picker("How to reach them", selection: $household.preferredChannel) {
                ForEach(HouseholdStore.SignalChannel.allCases) { channel in
                    Text(channel.title).tag(channel)
                }
            }
            .font(.bodyText)
            .frame(minHeight: 56)
            Text(household.preferredChannel.subtitle)
                .font(.bodyText)
                .foregroundColor(Color("secondaryText"))
        } header: {
            Text("My trusted person").font(.sectionTitle)
        } footer: {
            Text("The number stays on this phone. HELP texts only go to this person.")
                .font(.bodyText)
        }
    }

    // MARK: - 2. Family password

    private var familyPasswordSection: some View {
        Section {
            if let current = household.familyPassword(), !current.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your family password is").font(.bodyText)
                    Text(current)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .accessibilityLabel("Family password \(current)")
                }
                .frame(minHeight: 56)
            }
            Text("If somebody calls claiming to be family and can't say this word, hang up and call \(personName) at \(household.displayNumber).")
                .font(.bodyText)
            TextField("New family password", text: $newPassword)
                .font(.title2.weight(.bold))
                .autocorrectionDisabled()
                .frame(minHeight: 56)
            Button("Save new family password on this phone") {
                household.setFamilyPassword(newPassword)
                newPassword = ""
            }
            .font(.bodyTextEmphasized)
            .frame(minHeight: 56)
            .disabled(newPassword.trimmingCharacters(in: .whitespaces).count < 3)
            NavigationLink {
                FridgeCardView()
            } label: {
                rowLabel(icon: "printer.fill", title: "Print the fridge card",
                         detail: "Big words for the fridge door")
            }
            .frame(minHeight: 56)
        } header: {
            Text("Family password").font(.sectionTitle)
        } footer: {
            Text("Pick a word only your family knows. Not the dog's name, not a birthday.")
                .font(.bodyText)
        }
    }

    // MARK: - 3. Protection switches

    private var protectionSection: some View {
        Section {
            switchRow(title: "Label bad calls",
                      detail: "Known scam callers get labeled or blocked. \(callDirectoryStatus)",
                      isOn: $protectionEnabled)
            switchRow(title: "Sort junk texts",
                      detail: "Junk from strangers goes to the junk drawer, not beside family",
                      isOn: $smsScanningEnabled)
            switchRow(title: "Block known scams",
                      detail: "Block confirmed scam callers automatically",
                      isOn: $autoBlockScam)

            Text("Two switches live in your phone's Settings. This opens your phone's Settings. Come back here when done.")
                .font(.bodyTextEmphasized)
            Text("1. Settings → Phone → Call Blocking & Identification → ScammedNot ON\n2. Settings → Apps → Messages → Unknown & Spam → Filter Unknown Senders ON, then SMS Filtering → ScammedNot")
                .font(.bodyText)
            Button("Open my phone's Settings") { openPhoneSettings() }
                .font(.bodyTextEmphasized)
                .frame(minHeight: 56)

            Toggle("I turned on Silence Unknown Callers", isOn: $household.silenceUnknownConfirmed)
                .font(.bodyText).frame(minHeight: 56)
            Toggle("I turned on Filter Unknown Senders", isOn: $household.filterUnknownSmsConfirmed)
                .font(.bodyText).frame(minHeight: 56)
            Toggle("I turned on my carrier's scam block", isOn: $household.carrierProtectionConfirmed)
                .font(.bodyText).frame(minHeight: 56)
            Text("Carrier block: T-Mobile Scam Shield, AT&T ActiveArmor, or Verizon Call Filter — turn Block on.")
                .font(.bodyText)
                .foregroundColor(Color("secondaryText"))

            DisclosureGroup(isExpanded: $showMoreProtection) {
                Button("Edit junk-text words") { showKeywordEditor = true }
                    .font(.bodyText).frame(minHeight: 56)
                Text("Junk words: \(FilterRulesStore.shared.keywords.count) · Blocked senders: \(FilterRulesStore.shared.blockedSenders.count)")
                    .font(.bodyText)
                switchRow(title: "Save junk message text",
                          detail: "Keep the words of junk texts on this phone so you can review them",
                          isOn: $showSmsBody)
                Toggle(isOn: Binding(
                    get: { FilterRulesStore.shared.exceptionalCaptureEnabled },
                    set: { FilterRulesStore.shared.exceptionalCaptureEnabled = $0 }
                )) {
                    Text("Deep-check mode for hard cases").font(.bodyText)
                }
                .frame(minHeight: 56)
                if FilterRulesStore.shared.exceptionalCaptureEnabled {
                    Button("Deep-check a number") { showExceptionalReport = true }
                        .font(.bodyText).frame(minHeight: 56)
                }
                Toggle(isOn: Binding(
                    get: { FilterRulesStore.shared.networkAssistEnabled },
                    set: { FilterRulesStore.shared.networkAssistEnabled = $0 }
                )) {
                    Text("Extra network help (only if Kevin set it up)").font(.bodyText)
                }
                .frame(minHeight: 56)
            } label: {
                Text("More protection choices").font(.bodyTextEmphasized)
            }
            .frame(minHeight: 56)
        } header: {
            Text("Protection switches").font(.sectionTitle)
        } footer: {
            Text("A real bank can wait ten minutes. A scammer can't. That's how you tell them apart.")
                .font(.bodyText)
        }
    }

    // MARK: - 4. Learn

    private var learnSection: some View {
        Section {
            Button { showWalkthrough = true } label: {
                rowLabel(icon: "play.circle.fill", title: "Replay the walkthrough",
                         detail: "Six short steps, big words, captions on")
            }
            .frame(minHeight: 56)
            Button { showJunkExplainer = true } label: {
                rowLabel(icon: "tray.full.fill", title: "Where junk texts go",
                         detail: "Find a missing code or appointment text")
            }
            .frame(minHeight: 56)
            NavigationLink { LessonsView() } label: {
                rowLabel(icon: "book.fill", title: "Scam lessons",
                         detail: "Short lessons, plain words")
            }
            .frame(minHeight: 56)
            Link(destination: URL(string: "https://kevinasbury.com/list.html?src=app")!) {
                rowLabel(icon: "envelope.fill", title: "Get Scam Watch by email",
                         detail: "Free warnings. Only if you want them")
            }
            .frame(minHeight: 56)
        } header: {
            Text("Learn").font(.sectionTitle)
        }
    }

    // MARK: - 5. About

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Scammed? Not.").font(.bodyTextEmphasized)
                Spacer()
                Text("Version \(appVersion)").font(.bodyText)
                    .foregroundColor(Color("secondaryText"))
            }
            .frame(minHeight: 56)
            Text("A real person answers. No AI, period. HELP is not Emergency SOS — emergency means call 911.")
                .font(.bodyText)
            Link(destination: URL(string: "https://kevinasbury.com/privacy.html")!) {
                rowLabel(icon: "lock.fill", title: "Privacy promise",
                         detail: "What stays on this phone")
            }
            .frame(minHeight: 56)
            Link(destination: URL(string: "https://kevinasbury.com")!) {
                rowLabel(icon: "person.fill", title: "Help from Kevin",
                         detail: "kevinasbury.com")
            }
            .frame(minHeight: 56)
            Button(role: .destructive) { showResetConfirmation = true } label: {
                Label("Start over — clear \(personName) (\(household.displayNumber))",
                      systemImage: "arrow.counterclockwise")
                    .font(.bodyTextEmphasized)
            }
            .frame(minHeight: 56)
        } header: {
            Text("About").font(.sectionTitle)
        } footer: {
            Text("By Death By A Thousand. Your person, password, and messages stay on this phone.")
                .font(.bodyText)
        }
    }

    // MARK: - Pieces

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return b.isEmpty ? v : "\(v) (\(b))"
    }

    private func labeledField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.bodyTextEmphasized)
            TextField(label, text: text)
                .font(.title3)
                .frame(minHeight: 56)
        }
    }

    private func rowLabel(icon: String, title: String, detail: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.bodyText)
                Text(detail).font(.bodyText)
                    .foregroundColor(Color("secondaryText"))
            }
        } icon: {
            Image(systemName: icon).foregroundColor(AppTheme.accentColor)
        }
    }

    private func switchRow(title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.bodyText)
                Text(detail).font(.bodyText)
                    .foregroundColor(Color("secondaryText"))
            }
        }
        .tint(AppTheme.accentColor)
        .frame(minHeight: 56)
    }

    private func openPhoneSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func checkExtensionStatus() async {
        let status = await CallDirectoryManager.shared.getExtensionStatus()
        callDirectoryStatus = CallDirectoryManager.shared.statusDescription(for: status)
    }

    private func resetApp() {
        HouseholdStore.shared.resetForOnboarding()
        hasCompletedOnboarding = false
        Task {
            let context = SafeRingApp.sharedModelContainer.mainContext
            ScamStore(modelContext: context).clearAll()
        }
    }
}

/// One-screen explainer: where filtered texts land.
struct JunkDrawerExplainerView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Junk texts go in the junk drawer")
                        .font(.screenTitle)
                    Text("When junk-text sorting is on, texts from strangers are put aside so they don't sit beside messages from your family.")
                        .font(.largeBody)
                    Text("Looking for a delivery code or appointment text?")
                        .font(.bodyTextEmphasized)
                    Text("1. Open Messages.\n2. Tap Filters at the top.\n3. Look in Unknown Senders and Junk.")
                        .font(.largeBody)
                    Text("Found it there? It was sorted, not lost. Nothing is deleted by ScammedNot.")
                        .font(.largeBody)
                    Button("Got it") { dismiss() }
                        .font(.largeButtonLabel)
                        .frame(maxWidth: .infinity, minHeight: 60)
                }
                .padding(24)
            }
            .navigationTitle("Junk drawer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.font(.bodyTextEmphasized)
                }
            }
        }
    }
}

#Preview {
    NavigationStack { SettingsView() }
}

// MARK: - Six-step walkthrough (inlined: file not in target membership)
struct ScammedNotWalkthroughView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var muted = false
    @State private var speaker = AVSpeechSynthesizer()

    private struct Step {
        let headline: String
        let icon: String
        let caption: String   // verbatim voice line, ≥18pt on screen
    }

    private let steps: [Step] = [
        Step(headline: "Scammed? Not.", icon: "hand.raised.fill",
             caption: "Hi, I'm Kevin Asbury. I built ScammedNot so a scammer never gets the last word on your phone. No AI, period — a real person answers."),
        Step(headline: "Who do we reach?", icon: "person.fill.checkmark",
             caption: "First, pick the one person you trust most — your son, your daughter, a good friend. When something feels wrong, this app reaches them, nobody else. Read the number out loud: names can fool you, digits don't lie."),
        Step(headline: "Your family password", icon: "key.fill",
             caption: "Now pick a family password — a word only your family knows. If somebody calls claiming to be family and can't say it, you hang up. Simple as that."),
        Step(headline: "Two switches", icon: "switch.2",
             caption: "Two switches in your phone's Settings let ScammedNot label bad calls and sort junk texts into the junk drawer. I'll walk you right to them."),
        Step(headline: "One big button", icon: "sos.circle.fill",
             caption: "This is the whole app, right here. Something feels off? Tap HELP. It texts your trusted person to call you. Not sure? Still text them. That's what it's for."),
        Step(headline: "You're protected", icon: "checkmark.shield.fill",
             caption: "That's it — you're protected. HELP isn't 911; emergency means call 911. And if you ever want to hear this again, it's in Settings, under Learn. Scammed? Not."),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Button(muted ? "Voice off" : "Voice on") {
                        muted.toggle()
                        if muted { speaker.stopSpeaking(at: .immediate) }
                        else { speakCurrent() }
                    }
                    .font(.bodyTextEmphasized)
                    .frame(minHeight: 56)
                    .accessibilityLabel(muted ? "Turn walkthrough voice on" : "Mute walkthrough voice")
                    Spacer()
                    Button("Skip") { finish() }
                        .font(.bodyTextEmphasized)
                        .frame(minHeight: 56)
                        .accessibilityIdentifier("walkthroughSkip")
                }
                .padding(.horizontal)

                TabView(selection: $page) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                        stepView(step, index: i).tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .onChange(of: page) { _, _ in speakCurrent() }

                // Progress dots (words too, never color alone)
                VStack(spacing: 6) {
                    HStack(spacing: 10) {
                        ForEach(steps.indices, id: \.self) { i in
                            Circle()
                                .fill(i == page ? Color(red: 0.62, green: 0.52, blue: 0.34)
                                                : Color.gray.opacity(0.35))
                                .frame(width: 14, height: 14)
                        }
                    }
                    Text("Step \(page + 1) of \(steps.count)")
                        .font(.bodyText)
                        .accessibilityLabel("Step \(page + 1) of \(steps.count)")
                }
                .padding(.top, 8)

                HStack(spacing: 12) {
                    if page > 0 {
                        Button("Back") { withAnimation { page -= 1 } }
                            .font(.largeButtonLabel)
                            .frame(minWidth: 110, minHeight: 60)
                            .buttonStyle(.bordered)
                    }
                    Spacer()
                    if page < steps.count - 1 {
                        Button("Next") { withAnimation { page += 1 } }
                            .font(.largeButtonLabel)
                            .frame(minWidth: 140, minHeight: 60)
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.16, green: 0.15, blue: 0.14))
                    } else {
                        Button("Done") { finish() }
                            .font(.largeButtonLabel)
                            .frame(minWidth: 140, minHeight: 60)
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.28, green: 0.40, blue: 0.36))
                    }
                }
                .padding()
            }
            .background(Color(red: 0.97, green: 0.965, blue: 0.955))
            .navigationTitle("Walkthrough")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { speakCurrent() }
            .onDisappear { speaker.stopSpeaking(at: .immediate) }
        }
    }

    private func stepView(_ step: Step, index: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: step.icon)
                    .font(.system(size: 56))
                    .foregroundStyle(Color(red: 0.62, green: 0.52, blue: 0.34))
                    .accessibilityHidden(true)
                Text(step.headline)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color(red: 0.16, green: 0.15, blue: 0.14))
                    .fixedSize(horizontal: false, vertical: true)
                // Caption: verbatim voice line, 20pt, always on
                Text(step.caption)
                    .font(.system(size: 20))
                    .lineSpacing(6)
                    .foregroundStyle(Color(red: 0.20, green: 0.19, blue: 0.18))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("walkthroughCaption\(index)")
                if index == 0 {
                    Text("Preview voice for now — Kevin's own recording is coming.")
                        .font(.bodyText)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(28)
        }
    }

    private func speakCurrent() {
        speaker.stopSpeaking(at: .immediate)
        guard !muted else { return }
        let utterance = AVSpeechUtterance(string: steps[page].caption)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        speaker.speak(utterance)
    }

    private func finish() {
        speaker.stopSpeaking(at: .immediate)
        dismiss()
    }
}

// MARK: - Fridge card (inlined)
struct FridgeCardView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var household = HouseholdStore.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("SCAMMED? NOT.").font(.system(size: 34, weight: .bold))
                Text("Strange call or text asking for money?").font(.largeBody)
                Text("1. STOP. Don't tap links. Don't read out codes.\n2. HANG UP. A real bank can wait.\n3. TAP HELP in ScammedNot.\n4. WAIT for your trusted person to call.")
                    .font(.system(size: 20)).lineSpacing(8)
                Text("My trusted person: \(household.trustedContactName.isEmpty ? "________" : household.trustedContactName)")
                    .font(.largeBody)
                Text("Their number: \(household.displayNumber)").font(.largeBody)
                Text("Family password: \(household.familyPassword() ?? "________")")
                    .font(.system(size: 24, weight: .bold))
                Text("No secrecy. No gift cards. No wire. No codes.").font(.bodyTextEmphasized)
                Text("Emergency? Call 911. HELP is not Emergency SOS.").font(.bodyText)
                Text("Screenshot this and print it, or keep it on the fridge.")
                    .font(.bodyText).foregroundColor(Color("secondaryText"))
            }
            .padding(28)
        }
        .navigationTitle("Fridge card")
        .navigationBarTitleDisplayMode(.inline)
    }
}
