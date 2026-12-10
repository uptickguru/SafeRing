import Foundation
import CallKit
import UIKit
import UserNotifications

/// Posts a snapshot of protection toggles we can read from the OS / our stores.
/// HELP/SOS usage is reported separately in HelpSignaler.
enum ProtectionStatusReporter {
    static func reportOnLaunch() {
        Task { @MainActor in
            var meta: [String: Any] = [
                "platform": "ios",
                "app_version": AppConfig.appVersion,
                "build": AppConfig.buildNumber,
            ]

            let cd = await CallDirectoryManager.shared.getExtensionStatus()
            let cdStr: String
            switch cd {
            case .enabled: cdStr = "enabled"
            case .disabled: cdStr = "disabled"
            case .unknown: cdStr = "unknown"
            @unknown default: cdStr = "unknown"
            }
            meta["call_directory"] = cdStr
            meta["call_directory_count"] = CallDirectorySharedWriter.readCount()

            // Checklist flags we store (Apple has no public API for Silence Unknown / MF ON)
            meta["silence_unknown_confirmed"] = HouseholdStore.shared.silenceUnknownConfirmed
            meta["network_assist"] = FilterRulesStore.shared.networkAssistEnabled
            meta["exceptional_capture"] = FilterRulesStore.shared.exceptionalCaptureEnabled
            meta["keyword_count"] = FilterRulesStore.shared.keywords.count
            meta["blocked_sender_count"] = FilterRulesStore.shared.blockedSenders.count

            meta["notifications"] = await notificationStatus()

            meta["message_filter_os_readable"] = false
            meta["silence_unknown_os_readable"] = false
            meta["sms_call_reporting_os_readable"] = false

            ShieldAnalytics.event("protection_status", params: meta)
            ShieldAnalytics.comm(
                entryPoint: "protection/status",
                channel: "app",
                action: "snapshot",
                meta: meta
            )
            ShieldAnalytics.flushAsync()
        }
    }

    private static func notificationStatus() async -> String {
        await withCheckedContinuation { cont in
            UNUserNotificationCenter.current().getNotificationSettings { s in
                switch s.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    cont.resume(returning: "authorized")
                case .denied:
                    cont.resume(returning: "denied")
                case .notDetermined:
                    cont.resume(returning: "not_determined")
                @unknown default:
                    cont.resume(returning: "unknown")
                }
            }
        }
    }
}
