import Foundation

/// The built-in lists in filters.json.
struct FilterLists: Codable {
    struct Category: Codable {
        var domains: [String]
        var urlFilters: [String]
        var selectors: [String]
    }
    var ads: Category
    var trackers: Category
    var cookieBanners: Category
}

/// The larger lists in easylist.json, made by scripts/update_lists.py.
struct EasyList: Codable {
    struct Exception: Codable {
        var urlFilter: String
        /// Sites the exception applies to, or nil for every site.
        var sites: [String]?
    }
    var ads: [String]
    var trackers: [String]
    var selectors: [String]
    var noHidingSites: [String]
    var exceptions: [Exception]
}

/// One rule in Safari's content blocker format.
struct Rule: Codable, Equatable {
    struct Trigger: Codable, Equatable {
        var urlFilter: String
        var loadType: [String]?
        var ifDomain: [String]?
        enum CodingKeys: String, CodingKey {
            case urlFilter = "url-filter"
            case loadType = "load-type"
            case ifDomain = "if-domain"
        }
    }
    struct Action: Codable, Equatable {
        var type: String
        var selector: String?
    }
    var trigger: Trigger
    var action: Action
}

enum RuleBuilder {
    static func rules(lists: FilterLists, easyList: EasyList, settings: BlockerSettings) -> [Rule] {
        var categories: [FilterLists.Category] = []
        if settings.blockAds { categories.append(lists.ads) }
        if settings.blockTrackers { categories.append(lists.trackers) }
        if settings.hideCookieBanners { categories.append(lists.cookieBanners) }

        var rules: [Rule] = []

        // Hiding comes first, so sites that break without their ad boxes can opt out
        // without also switching off the blocking rules below.
        if settings.blockAds {
            for start in stride(from: 0, to: easyList.selectors.count, by: 200) {
                let group = easyList.selectors[start..<min(start + 200, easyList.selectors.count)]
                rules.append(hide(group.joined(separator: ",")))
            }
            rules.append(ignorePrevious(on: easyList.noHidingSites))
        }

        for category in categories {
            rules += category.domains.map(blockDomain)
            rules += category.urlFilters.map(block)
            // Separate rules, so one selector can't disable the others.
            rules += category.selectors.map(hide)
        }
        var domains = Set<String>()
        if settings.blockAds { domains.formUnion(easyList.ads) }
        if settings.blockTrackers { domains.formUnion(easyList.trackers) }
        for category in categories { domains.subtract(category.domains) }
        rules += domains.sorted().map(blockDomain)
        if !domains.isEmpty {
            rules += easyList.exceptions.map { ignorePrevious(on: $0.sites, filter: $0.urlFilter) }
        }

        rules += settings.blockedDomains.compactMap(Domain.normalize).map(blockDomain)

        // Must come last: it cancels every rule before it on these sites.
        let allowed = settings.allowedSites.compactMap(Domain.normalize)
        if !allowed.isEmpty {
            rules.append(ignorePrevious(on: allowed))
        }

        // Safari rejects an empty list, so use a rule that never matches.
        if rules.isEmpty { rules.append(block("^https?://ad-blocker-off\\.invalid/")) }
        return rules
    }

    /// Blocks a domain and its subdomains when another site loads them.
    /// Visiting the domain directly still works.
    private static func blockDomain(_ domain: String) -> Rule {
        let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
        return block("^[a-z]+://([^/:]+\\.)?\(escaped)[/:]")
    }

    private static func block(_ filter: String) -> Rule {
        Rule(trigger: .init(urlFilter: filter, loadType: ["third-party"]),
             action: .init(type: "block"))
    }

    private static func ignorePrevious(on sites: [String]?, filter: String = ".*") -> Rule {
        Rule(trigger: .init(urlFilter: filter, ifDomain: sites?.map { "*" + $0 }),
             action: .init(type: "ignore-previous-rules"))
    }

    private static func hide(_ selector: String) -> Rule {
        Rule(trigger: .init(urlFilter: ".*"),
             action: .init(type: "css-display-none", selector: selector))
    }
}
