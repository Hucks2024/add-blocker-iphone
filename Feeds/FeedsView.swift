import SwiftUI
import WebKit

struct FeedsView: View {
    @AppStorage("site") private var site = Site.instagram
    @AppStorage("removeAds") private var removeAds = true
    @AppStorage("networkOnly") private var networkOnly = true
    @StateObject private var instagram: FeedPage
    @StateObject private var linkedIn: FeedPage
    @State private var showSettings = false

    init() {
        let saved = UserDefaults.standard
        let options = FeedOptions(
            removeAds: saved.object(forKey: "removeAds") as? Bool ?? true,
            networkOnly: saved.object(forKey: "networkOnly") as? Bool ?? true)
        _instagram = StateObject(wrappedValue: FeedPage(site: .instagram, options: options))
        _linkedIn = StateObject(wrappedValue: FeedPage(site: .linkedIn, options: options))
    }

    private func page(for site: Site) -> FeedPage {
        site == .instagram ? instagram : linkedIn
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                ForEach(Site.allCases) { item in
                    PageView(page: page(for: item))
                        .opacity(item == site ? 1 : 0)
                        .allowsHitTesting(item == site)
                        .accessibilityHidden(item != site)
                }
            }
        }
        .background(Color(.systemBackground))
        .sheet(isPresented: $showSettings) {
            SettingsView(removeAds: $removeAds, networkOnly: $networkOnly) {
                instagram.goHome()
                linkedIn.goHome()
            }
        }
        .onChange(of: removeAds) { value in
            let options = FeedOptions(removeAds: value, networkOnly: networkOnly)
            instagram.apply(options)
            linkedIn.apply(options)
        }
        .onChange(of: networkOnly) { value in
            linkedIn.apply(FeedOptions(removeAds: removeAds, networkOnly: value))
        }
    }

    private var header: some View {
        HStack(spacing: 22) {
            ForEach(Site.allCases) { item in
                Button {
                    if item == site { page(for: item).scrollToTop() }
                    withAnimation(.easeOut(duration: 0.15)) { site = item }
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    VStack(spacing: 5) {
                        Text(item.rawValue)
                            .font(.title3.weight(item == site ? .bold : .medium))
                            .foregroundStyle(item == site ? Color.primary : Color.secondary)
                        Capsule()
                            .fill(item == site ? item.tint : .clear)
                            .frame(height: 3)
                    }
                    .fixedSize()
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == site ? .isSelected : [])
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .overlay(alignment: .bottom) { Divider() }
    }
}

private struct PageView: View {
    @ObservedObject var page: FeedPage

    var body: some View {
        WebView(webView: page.webView)
            .ignoresSafeArea(.container, edges: .bottom)
            .overlay(alignment: .top) {
                if page.isLoading {
                    ProgressView().padding(.top, 24)
                }
            }
            .overlay {
                if page.failed {
                    VStack(spacing: 14) {
                        Image(systemName: "wifi.slash").font(.largeTitle)
                        Text("\(page.site.rawValue) didn't load").font(.headline)
                        Text("Check your connection, then try again.").foregroundStyle(.secondary)
                        Button("Try again") { page.goHome() }.buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
                }
            }
    }
}

private struct WebView: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

private struct SettingsView: View {
    @Binding var removeAds: Bool
    @Binding var networkOnly: Bool
    let afterSignOut: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var confirmSignOut = false

    /// Matches the build number shown in TestFlight.
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Adverts", selection: $removeAds) {
                        Text("Remove").tag(true)
                        Text("Blur").tag(false)
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Adverts")
                } footer: {
                    Text("Adverts in stories and reels are always blurred. If a normal post goes missing, choose Blur to see what was caught.")
                }
                Section {
                    Toggle("Only my network", isOn: $networkOnly)
                } header: {
                    Text("LinkedIn feed")
                } footer: {
                    Text("Shows people and pages you follow, and posts your connections liked, commented on or reposted. Posts by 3rd+ people are always left out. Works when LinkedIn is in English.")
                }
                Section {
                    Button("Sign out of both", role: .destructive) { confirmSignOut = true }
                } footer: {
                    Text("You sign in on Instagram's and LinkedIn's own pages. This app doesn't read, save or send your password. Your sign-in stays on this iPhone.")
                }
                Section {
                    LabeledContent("Version", value: Self.version)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Sign out of Instagram and LinkedIn?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) {
                    Task {
                        await WKWebsiteDataStore.default().removeData(
                            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
                        afterSignOut()
                        dismiss()
                    }
                }
            }
        }
    }
}
