import SwiftUI
import AVFoundation
import Speech

/// Protect Call — notice-first, then room-mic STT (not simultaneous with TTS).
/// 50-state posture: audible warning before listen; no audio archive; user-started only.
/// Honesty: room mic only — not a private cellular tap.
struct ProtectModeView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var phase: Phase = .coach
    @State private var status = "Ready"
    @State private var lastHeard = ""
    @State private var errorText: String?
    @State private var speakerConfirmed = false
    @State private var legalAck = false

    @StateObject private var engine = ProtectAudioEngine()

    enum Phase: Equatable {
        case coach
        case announcing
        case listening
        case stopped
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(Color(red: 0.48, green: 0.22, blue: 0.24))
                Text("PROTECT CALL")
                    .font(.system(size: 28, weight: .bold))
                    .tracking(1)
                Text(status)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                if phase == .coach {
                    Text("We play a short warning first so the other person can hear it. Then this phone listens in the room for scam phrases. Audio is not saved.")
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    Toggle("Speaker is on (I confirmed)", isOn: $speakerConfirmed)
                        .padding(.horizontal)
                    Toggle("I understand others may hear a warning", isOn: $legalAck)
                        .padding(.horizontal)

                    Button(action: startProtect) {
                        Text("Start Protect")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(canStart
                                          ? Color(red: 0.48, green: 0.22, blue: 0.24)
                                          : Color.gray.opacity(0.45))
                            )
                    }
                    .disabled(!canStart)
                    .padding(.horizontal)
                }

                if phase == .announcing {
                    ProgressView()
                        .padding(.top, 8)
                    Text("Playing warning… listening starts after it finishes.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                if phase == .listening {
                    if !lastHeard.isEmpty {
                        Text("Heard: \(lastHeard)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                    }
                    Button("Stop") { stopAll() }
                        .font(.headline)
                        .padding()
                }

                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Text("Does not secretly tap a normal cell call. Uses this phone’s microphone in the room. No call audio is uploaded or kept as a recording.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
                Spacer(minLength: 0)
            }
            .padding(.top, 24)
            .background(Color(red: 0.97, green: 0.965, blue: 0.955).ignoresSafeArea())
            .navigationTitle("HumanAnswer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        stopAll()
                        dismiss()
                    }
                }
            }
            .onDisappear { stopAll() }
            .onReceive(engine.$lastHeard) { lastHeard = $0 }
            .onReceive(engine.$statusText) { status = $0 }
            .onReceive(engine.$phase) { p in
                switch p {
                case .idle: if phase == .listening || phase == .announcing { phase = .stopped }
                case .announcing: phase = .announcing
                case .listening: phase = .listening
                case .failed:
                    phase = .coach
                }
            }
            .onReceive(engine.$lastError) { errorText = $0 }
        }
    }

    private var canStart: Bool { speakerConfirmed && legalAck }

    private func startProtect() {
        errorText = nil
        guard canStart else { return }
        phase = .announcing
        status = "Requesting permissions…"
        engine.startNoticeThenListen()
    }

    private func stopAll() {
        engine.stop()
        phase = .stopped
        status = "Stopped"
    }
}

// MARK: - Engine (sequential: TTS notice → then mic STT; never both at once)

@MainActor
final class ProtectAudioEngine: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    enum EngPhase { case idle, announcing, listening, failed }

    @Published var phase: EngPhase = .idle
    @Published var statusText = "Ready"
    @Published var lastHeard = ""
    @Published var lastError: String?

    private let synthesizer = AVSpeechSynthesizer()
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var afterAnnounce: (() -> Void)?
    private var riskCooldownUntil = Date.distantPast

    private let announce =
        "This call is being protected by family safety software. Hang up if you are not who you claim to be."

    private let riskKeys = [
        "gift card", "wire transfer", "social security", "irs", "warrant",
        "bitcoin", "crypto", "remote access", "anydesk", "teamviewer",
        "apple support", "bank freeze", "amazon refund", "medicare"
    ]

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func startNoticeThenListen() {
        lastError = nil
        lastHeard = ""
        stopListeningOnly()

        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] micOK in
            Task { @MainActor in
                guard let self else { return }
                guard micOK else {
                    self.fail("Microphone permission denied. Enable in Settings.")
                    return
                }
                SFSpeechRecognizer.requestAuthorization { auth in
                    Task { @MainActor in
                        guard auth == .authorized else {
                            self.fail("Speech recognition not allowed. Enable in Settings.")
                            return
                        }
                        self.playNoticeThenListen()
                    }
                }
            }
        }
    }

    private func playNoticeThenListen() {
        phase = .announcing
        statusText = "Playing warning on Speaker…"
        afterAnnounce = { [weak self] in
            self?.beginListening()
        }
        do {
            try activateSession(preferMic: false)
            try? AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
            let u = AVSpeechUtterance(string: announce)
            u.voice = AVSpeechSynthesisVoice(language: "en-US")
            u.rate = 0.47
            u.volume = 1.0
            synthesizer.stopSpeaking(at: .immediate)
            synthesizer.speak(u)
        } catch {
            fail(humanSessionError(error))
        }
    }

    private func beginListening() {
        stopListeningOnly()
        phase = .listening
        statusText = "Listening in the room…"
        do {
            try activateSession(preferMic: true)
            try? AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)

            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if #available(iOS 13, *) {
                req.requiresOnDeviceRecognition = true
            }
            request = req

            let input = audioEngine.inputNode
            let format = input.outputFormat(forBus: 0)
            // Invalid format mid-call → fail clearly
            guard format.sampleRate > 0, format.channelCount > 0 else {
                fail("Mic format not ready. Stay on the call, Speaker on, try again.")
                return
            }
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                req.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()

            task = recognizer?.recognitionTask(with: req) { [weak self] result, error in
                guard let self else { return }
                Task { @MainActor in
                    if let result {
                        let text = result.bestTranscription.formattedString
                        self.lastHeard = String(text.suffix(180))
                        if self.containsRisk(text) {
                            self.handleRiskHit()
                        }
                    }
                    if let error, (error as NSError).code != 1 {
                        // code 1 often cancellation
                        self.statusText = "Listen paused — \(error.localizedDescription)"
                    }
                }
            }
        } catch {
            fail(humanSessionError(error))
        }
    }

    /// Risk: stop STT, re-announce, then listen again — never TTS+STT together.
    private func handleRiskHit() {
        guard Date() > riskCooldownUntil else { return }
        riskCooldownUntil = Date().addingTimeInterval(12)
        statusText = "Possible scam language — warning again…"
        stopListeningOnly()
        phase = .announcing
        afterAnnounce = { [weak self] in
            self?.beginListening()
        }
        do {
            try activateSession(preferMic: false)
            try? AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
            let u = AVSpeechUtterance(string: announce)
            u.voice = AVSpeechSynthesisVoice(language: "en-US")
            u.rate = 0.47
            synthesizer.speak(u)
        } catch {
            // Fall back to listening without second announce
            beginListening()
        }
    }

    private func containsRisk(_ text: String) -> Bool {
        let t = text.lowercased()
        return riskKeys.contains { t.contains($0) }
    }

    private func activateSession(preferMic: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [])

        var ladder: [(AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)] = [
            (.playAndRecord, .voiceChat, [.mixWithOthers, .defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]),
            (.playAndRecord, .default, [.mixWithOthers, .defaultToSpeaker, .allowBluetooth]),
            (.playAndRecord, .default, [.mixWithOthers, .defaultToSpeaker]),
        ]
        if !preferMic {
            ladder.insert((.playback, .spokenAudio, [.mixWithOthers]), at: 0)
            ladder.append((.playAndRecord, .measurement, [.mixWithOthers, .defaultToSpeaker]))
        } else {
            ladder.append((.playAndRecord, .measurement, [.mixWithOthers, .defaultToSpeaker]))
        }

        var last: Error?
        for (cat, mode, opts) in ladder {
            do {
                try session.setCategory(cat, mode: mode, options: opts)
                // Activate WITHOUT notifyOthersOnDeactivation
                try session.setActive(true, options: [])
                return
            } catch {
                last = error
            }
        }
        throw last ?? NSError(domain: "ProtectAudio", code: -1, userInfo: [NSLocalizedDescriptionKey: "Audio session failed"])
    }

    private func stopListeningOnly() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
    }

    func stop() {
        afterAnnounce = nil
        synthesizer.stopSpeaking(at: .immediate)
        stopListeningOnly()
        try? AVAudioSession.sharedInstance().setActive(false, options: [])
        phase = .idle
        statusText = "Stopped"
    }

    private func fail(_ message: String) {
        stopListeningOnly()
        synthesizer.stopSpeaking(at: .immediate)
        lastError = message
        statusText = "Blocked"
        phase = .failed
    }

    private func humanSessionError(_ error: Error) -> String {
        let ns = error as NSError
        if ns.domain == NSOSStatusErrorDomain || "\(error)".contains("561017449") {
            return "Audio busy. Stay on the Phone call, turn on Speaker, return here, try again."
        }
        return error.localizedDescription
    }

    // MARK: AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            let next = self.afterAnnounce
            self.afterAnnounce = nil
            next?()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.afterAnnounce = nil
        }
    }
}
