import Foundation
import Combine

/// App shell mode + free plan gates for HumanAnswer.
/// Free = Protect + filters; Personal/Trusted = + HELP person; Solo = screen-only, no trusted person.
@MainActor
final class AppModeStore: ObservableObject {
    static let shared = AppModeStore()

    enum Role: String, CaseIterable, Identifiable {
        case senior
        case solo
        case caretaker

        var id: String { rawValue }

        var title: String {
            switch self {
            case .senior: return "Personal"
            case .solo: return "Just me"
            case .caretaker: return "Trusted contact"
            }
        }

        var subtitle: String {
            switch self {
            case .senior:
                return "This is your phone — big HELP, filters, one person to reach."
            case .solo:
                return "Screen calls & junk mail only — no trusted person to set up."
            case .caretaker:
                return "You're their backup — alerts, approve talk, stay in the loop."
            }
        }

        var icon: String {
            switch self {
            case .senior: return "figure.stand"
            case .solo: return "person.crop.circle"
            case .caretaker: return "person.2.fill"
            }
        }

        /// Needs a household trusted contact number to finish setup.
        var requiresTrustedContact: Bool {
            switch self {
            case .solo: return false
            case .senior, .caretaker: return true
            }
        }

        /// Personal lock applies to Personal only (not Solo).
        var supportsPersonalLock: Bool { self == .senior }
    }


    enum DisplayDensity: String, CaseIterable, Identifiable {
        case easy
        case standard

        var id: String { rawValue }

        var title: String {
            switch self {
            case .easy: return "Easy"
            case .standard: return "Standard"
            }
        }

        var subtitle: String {
            switch self {
            case .easy:
                return "Giant HELP. Fewer choices on the home screen."
            case .standard:
                return "More tools on home — Protect and status first. Clean modern look."
            }
        }
    }

    enum Plan: String, CaseIterable, Identifiable {
        case free
        case family

        var id: String { rawValue }

        var title: String {
            switch self {
            case .free: return "Call safety"
            case .family: return "Family"
            }
        }

        var blurb: String {
            switch self {
            case .free:
                return "Call labels, junk filter & HELP free. Add a person anytime."
            case .family:
                return "More trusted contacts + full SafeCall trunk when unlocked."
            }
        }
    }

    private enum Keys {
        static let role = "gmg.appRole"
        static let plan = "gmg.planTier"
        static let density = "gmg.displayDensity"
    }

    private enum LockKeys {
        static let pinAccount = "safering.senior-mode-pin"
        static let lockEnabled = "gmg.seniorLockEnabled"
    }

    /// When true and role is Personal (stored key senior), switching away requires the 6-digit code.
    @Published var seniorLockEnabled: Bool {
        didSet { defaults.set(seniorLockEnabled, forKey: LockKeys.lockEnabled) }
    }

    @Published private(set) var hasSeniorLockPin: Bool


    private let defaults: UserDefaults

    @Published var role: Role {
        didSet { defaults.set(role.rawValue, forKey: Keys.role) }
    }

    @Published var plan: Plan {
        didSet {
            if !SubscriptionGate.enabled && plan != .free { plan = .free; return }
            defaults.set(plan.rawValue, forKey: Keys.plan)
        }
    }

    /// Easy = giant HELP home. Standard = tools-forward home. Free; set at signup.
    @Published var displayDensity: DisplayDensity {
        didSet { defaults.set(displayDensity.rawValue, forKey: Keys.density) }
    }

    var isEasyHome: Bool { displayDensity == .easy }

    var isSolo: Bool { role == .solo }

    /// Free always allows Protect. Paid gates are elsewhere later.
    var protectIncluded: Bool { true }

    /// Free hard-cap: Solo = 0; Personal/Trusted free = 1; Family = 8.
    var maxTrustedContacts: Int {
        if role == .solo { return 0 }
        if !SubscriptionGate.enabled { return 1 }
        switch plan {
        case .free: return 1
        case .family: return 8
        }
    }

    var isFree: Bool {
        if !SubscriptionGate.enabled { return true }
        return plan == .free
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.role = Role(rawValue: defaults.string(forKey: Keys.role) ?? "") ?? .senior
        self.plan = Plan(rawValue: defaults.string(forKey: Keys.plan) ?? "") ?? .free
        if !SubscriptionGate.enabled { self.plan = .free }
        self.displayDensity = DisplayDensity(rawValue: defaults.string(forKey: Keys.density) ?? "") ?? .easy
        self.seniorLockEnabled = defaults.bool(forKey: LockKeys.lockEnabled)
        self.hasSeniorLockPin = KeychainStore.get(account: LockKeys.pinAccount) != nil
    }

    /// Suggested density when role is chosen during onboarding (user can override).
    func suggestDensityForCurrentRole() {
        switch role {
        case .senior: displayDensity = .easy
        case .solo, .caretaker: displayDensity = .standard
        }
    }

    func reset() {
        role = .senior
        plan = .free
        displayDensity = .easy
        seniorLockEnabled = false
        clearSeniorLockPin()
        defaults.removeObject(forKey: Keys.role)
        defaults.removeObject(forKey: Keys.plan)
        defaults.removeObject(forKey: Keys.density)
        defaults.removeObject(forKey: LockKeys.lockEnabled)
    }

    /// Set or replace the 6-digit Personal lock code (digits only).
    @discardableResult
    func setSeniorLockPin(_ pin: String) -> Bool {
        let digits = pin.filter(\.isNumber)
        guard digits.count == 6 else { return false }
        KeychainStore.set(digits, account: LockKeys.pinAccount)
        hasSeniorLockPin = true
        seniorLockEnabled = true
        return true
    }

    func clearSeniorLockPin() {
        KeychainStore.delete(account: LockKeys.pinAccount)
        hasSeniorLockPin = false
        seniorLockEnabled = false
    }

    func verifySeniorLockPin(_ pin: String) -> Bool {
        guard let stored = KeychainStore.get(account: LockKeys.pinAccount) else { return false }
        return pin.filter(\.isNumber) == stored
    }

    /// Returns false if change is blocked (caller should prompt for PIN).
    func canLeaveSeniorMode() -> Bool {
        if role != .senior { return true }
        if !seniorLockEnabled || !hasSeniorLockPin { return true }
        return false
    }

    func unlockAndSetRole(_ newRole: Role, pin: String) -> Bool {
        if newRole == .senior {
            role = .senior
            return true
        }
        if role == .senior && seniorLockEnabled && hasSeniorLockPin {
            guard verifySeniorLockPin(pin) else { return false }
        }
        role = newRole
        return true
    }


    func applyUitestIfNeeded() {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-uitest-role"), args.indices.contains(i + 1) {
            if let r = Role(rawValue: args[i + 1].lowercased()) { role = r }
        }
        if args.contains("-uitest-caretaker") { role = .caretaker }
        if args.contains("-uitest-senior") { role = .senior }
        if args.contains("-uitest-solo") { role = .solo }
        if args.contains("-uitest-easy") { displayDensity = .easy }
        if args.contains("-uitest-standard") { displayDensity = .standard }
        if let i = args.firstIndex(of: "-uitest-density"), args.indices.contains(i + 1) {
            if let d = DisplayDensity(rawValue: args[i + 1].lowercased()) { displayDensity = d }
        }
    }
}

/// Subscription code ships in the binary. The switch stays off until Kevin turns it on.
enum SubscriptionGate {
    static let enabled = false
}
