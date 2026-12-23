// Checks the shared code, then writes rule lists for webkit_test.py.
// Usage: rule_tests <ContentBlocker folder> <output directory>
import Foundation

func check(_ ok: Bool, _ name: String) {
    print(ok ? "ok   \(name)" : "FAIL \(name)")
    if !ok { exit(1) }
}

let output = URL(fileURLWithPath: CommandLine.arguments[2])
let input = URL(fileURLWithPath: CommandLine.arguments[1])
let lists = try JSONDecoder().decode(
    FilterLists.self, from: Data(contentsOf: input.appendingPathComponent("filters.json")))
let easyList = try JSONDecoder().decode(
    EasyList.self, from: Data(contentsOf: input.appendingPathComponent("easylist.json")))

check(Domain.normalize(" https://www.Example.com/a?b ") == "example.com", "URL becomes domain")
check(Domain.normalize("shop.example.co.uk:8080") == "shop.example.co.uk", "port removed")
for bad in ["", "example", "a..com", "exa mple.com", "*.example.com", "münchen.de", "-a.com", ".com"] {
    check(Domain.normalize(bad) == nil, "rejects '\(bad)'")
}

let builtIn = lists.ads.domains + lists.trackers.domains
check(builtIn.allSatisfy { Domain.normalize($0) == $0 }, "built-in domains are valid")
check(Set(builtIn).count == builtIn.count, "no duplicate domains")
check((easyList.ads + easyList.trackers).allSatisfy { Domain.normalize($0) != nil }, "EasyList domains are valid")

var custom = BlockerSettings()
custom.hideCookieBanners = true
custom.allowedSites = ["allowed.test"]
custom.blockedDomains = ["custom.test"]
let file = output.appendingPathComponent("settings.json")
try SettingsStore.save(custom, to: file)
check(SettingsStore.load(from: file) == custom, "settings survive save and load")

let off = BlockerSettings(blockAds: false, blockTrackers: false)
for (name, settings) in [("default", BlockerSettings()), ("custom", custom), ("off", off)] {
    let rules = RuleBuilder.rules(lists: lists, easyList: easyList, settings: settings)
    check((1...45_000).contains(rules.count), "\(name): \(rules.count) rules")
    try JSONEncoder().encode(rules).write(to: output.appendingPathComponent("\(name).json"))
}
