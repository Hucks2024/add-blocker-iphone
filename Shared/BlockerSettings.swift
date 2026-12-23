import Foundation

/// What the user has chosen. Written by the app, read by the Safari extension.
struct BlockerSettings: Codable, Equatable {
    var blockAds = true
    var blockTrackers = true
    var hideCookieBanners = false
    /// Sites where nothing is blocked.
    var allowedSites: [String] = []
    /// Extra domains the user wants blocked.
    var blockedDomains: [String] = []
}

/// Stores settings in the App Group container, which both targets can reach.
enum SettingsStore {
    static var groupID: String? {
        Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String
    }

    #if os(iOS)
    static var fileURL: URL? {
        guard let groupID else { return nil }
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appendingPathComponent("settings.json")
    }
    #else
    // App Groups only exist on Apple platforms; tests pass URLs explicitly.
    static var fileURL: URL? { nil }
    #endif

    enum StoreError: LocalizedError {
        case noSharedContainer
        var errorDescription: String? {
            "The app can't share settings with Safari. In Xcode, check that both targets have the same App Group."
        }
    }

    static func load(from url: URL? = fileURL) -> BlockerSettings {
        guard let url,
              let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder().decode(BlockerSettings.self, from: data)
        else { return BlockerSettings() }
        return settings
    }

    static func save(_ settings: BlockerSettings, to url: URL? = fileURL) throws {
        guard let url else { throw StoreError.noSharedContainer }
        try JSONEncoder().encode(settings).write(to: url, options: .atomic)
    }
}
