import Foundation

/// Safari calls this whenever the app asks it to reload the rules.
final class ContentBlockerRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        do {
            guard let listURL = Bundle.main.url(forResource: "filters", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            let lists = try JSONDecoder().decode(FilterLists.self, from: Data(contentsOf: listURL))
            let rules = RuleBuilder.rules(lists: lists, settings: SettingsStore.load())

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
}
