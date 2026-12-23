import Foundation
import SafariServices

@MainActor
final class BlockerModel: ObservableObject {
    enum Status { case checking, on, off }

    @Published private(set) var status = Status.checking
    @Published private(set) var errorMessage: String?
    @Published var settings: BlockerSettings {
        didSet {
            if settings != oldValue { apply() }
        }
    }

    private let extensionID = (Bundle.main.bundleIdentifier ?? "") + ".ContentBlocker"
    private var reloadTask: Task<Void, Never>?

    init() {
        settings = SettingsStore.load()
    }

    /// Checks whether the extension is switched on in Safari's settings.
    func refreshStatus() async {
        do {
            let state = try await SFContentBlockerManager.stateOfContentBlocker(withIdentifier: extensionID)
            status = state.isEnabled ? .on : .off
        } catch {
            status = .off
        }
    }

    /// Saves settings, then has Safari rebuild its rules.
    func apply() {
        do {
            try SettingsStore.save(settings)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        // Wait for the previous reload, so the last change always wins.
        let previous = reloadTask
        reloadTask = Task {
            await previous?.value
            do {
                try await SFContentBlockerManager.reloadContentBlocker(withIdentifier: extensionID)
                errorMessage = nil
            } catch {
                // Before it's switched on in Safari, the "Not turned on yet" message covers this.
                guard status == .on else { return }
                errorMessage = "Safari couldn't load the rules: \(error.localizedDescription)"
            }
        }
    }
}
