import Foundation

enum DeepLinkRoute: Equatable {
    case protect
    case scanText
    case help
    case widgets
    case home
    case contact
    case easy
}

enum DeepLinkHandler {
    static func parse(_ url: URL) -> DeepLinkRoute? {
        let scheme = (url.scheme ?? "").lowercased()
        guard scheme == "scamguard" || scheme == "safering" else { return nil }
        let host = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        switch host {
        case "protect": return .protect
        case "scan-text", "scantext": return .scanText
        case "help": return .help
        case "widgets": return .widgets
        case "home", "": return .home
        case "contact", "contacts": return .contact
        case "easy", "big": return .easy
        default: return .home
        }
    }
}
