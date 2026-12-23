import Foundation

/// Safari calls this whenever the app asks it to reload the rules.
final class ContentBlockerRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        do {
            let rules = RuleBuilder.rules(
                lists: try load(FilterLists.self, from: "filters"),
                easyList: try load(EasyList.self, from: "easylist"),
                settings: SettingsStore.load())

            let output = FileManager.default.temporaryDirectory
                .appendingPathComponent("blockerList.json")
            try JSONEncoder().encode(rules).write(to: output, options: .atomic)

            guard let attachment = NSItemProvider(contentsOf: output) else {
                throw CocoaError(.fileReadUnknown)
            }
            let item = NSExtensionItem()
            item.attachments = [attachment]
            context.completeRequest(returningItems: [item])
        } catch {
            context.cancelRequest(withError: error)
        }
    }

    private func load<T: Decodable>(_ type: T.Type, from name: String) throws -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(type, from: Data(contentsOf: url))
    }
}
