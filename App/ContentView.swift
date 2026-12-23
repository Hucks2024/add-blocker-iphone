import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: BlockerModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Form {
                Section { statusRow }

                if let message = model.errorMessage {
                    Section {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Toggle("Block ads", isOn: $model.settings.blockAds)
                    Toggle("Block trackers", isOn: $model.settings.blockTrackers)
                    Toggle("Hide cookie banners", isOn: $model.settings.hideCookieBanners)
                } header: {
                    Text("Blocking")
                } footer: {
                    Text("Reload any open pages to see changes. Hiding cookie banners can stop some sites from scrolling.")
                }

                Section {
                    NavigationLink {
                        DomainListView(
                            title: "Allowed sites",
                            explanation: "Nothing is blocked on these sites. Add a site here if it doesn't work properly.",
                            domains: $model.settings.allowedSites)
                    } label: {
                        LabeledContent("Allowed sites", value: "\(model.settings.allowedSites.count)")
                    }
                    NavigationLink {
                        DomainListView(
                            title: "Extra blocked domains",
                            explanation: "Content from these domains is blocked when it appears on other sites.",
                            domains: $model.settings.blockedDomains)
                    } label: {
                        LabeledContent("Extra blocked domains", value: "\(model.settings.blockedDomains.count)")
                    }
                }
            }
            .navigationTitle("Ad Blocker")
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await model.refreshStatus() }
            }
        }
        .task {
            await model.refreshStatus()
            // Picks up new built-in lists after an app update.
            model.apply()
        }
    }

    @ViewBuilder private var statusRow: some View {
        switch model.status {
        case .checking:
            Label("Checking Safari…", systemImage: "hourglass")
        case .on:
            Label("On in Safari", systemImage: "checkmark.shield.fill")
                .foregroundStyle(.green)
        case .off:
            VStack(alignment: .leading, spacing: 8) {
                Label("Not turned on yet", systemImage: "shield.slash")
                    .font(.headline)
                Text("Open Settings → Apps → Safari → Extensions, then turn on Ad Blocker. On iOS 17 or earlier, Safari is in the main Settings list.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct DomainListView: View {
    let title: String
    let explanation: String
    @Binding var domains: [String]

    @State private var entry = ""
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("example.com", text: $entry)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(entry.isEmpty)
                }
                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(.red)
                }
            } footer: {
                Text(explanation)
            }

            Section {
                ForEach(domains, id: \.self) { Text($0) }
                    .onDelete { domains.remove(atOffsets: $0) }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func add() {
        guard let domain = Domain.normalize(entry) else {
            problem = "Enter a website address, such as example.com."
            return
        }
        problem = nil
        entry = ""
        if !domains.contains(domain) {
            domains = (domains + [domain]).sorted()
        }
    }
}
