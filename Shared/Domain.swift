import Foundation

enum Domain {
    /// Turns what someone types or pastes ("https://www.Example.com/page") into
    /// "example.com". Returns nil if it isn't a plain domain name: one bad entry
    /// would make Safari reject the entire rule list.
    static func normalize(_ input: String) -> String? {
        var host = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let scheme = host.range(of: "://") {
            host = String(host[scheme.upperBound...])
        }
        host = String(host.prefix { !"/?#:".contains($0) })
        if host.hasPrefix("www.") { host.removeFirst(4) }

        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, host.utf8.count <= 253 else { return nil }
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789-")
        for label in labels {
            guard !label.isEmpty, label.utf8.count <= 63,
                  label.allSatisfy(allowed.contains),
                  !label.hasPrefix("-"), !label.hasSuffix("-")
            else { return nil }
        }
        return host
    }
}
