import SwiftUI

enum Site: String, CaseIterable, Identifiable {
    case instagram = "Instagram"
    case linkedIn = "LinkedIn"

    var id: Self { self }

    var home: URL {
        switch self {
        case .instagram: return URL(string: "https://www.instagram.com/")!
        case .linkedIn: return URL(string: "https://www.linkedin.com/feed/")!
        }
    }

    var tint: Color {
        switch self {
        case .instagram: return .pink
        case .linkedIn: return .blue
        }
    }

    /// Pages that may open inside this tab. Everything else goes to Safari.
    /// Instagram accounts can be managed and signed in to through Meta's own sites.
    private var domains: [String] {
        switch self {
        case .instagram: return ["instagram.com", "facebook.com", "meta.com"]
        case .linkedIn: return ["linkedin.com"]
        }
    }

    func contains(_ url: URL) -> Bool {
        if url.absoluteString == "about:blank" { return true }
        guard url.scheme == "https", let host = url.host?.lowercased() else { return false }
        return domains.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}
