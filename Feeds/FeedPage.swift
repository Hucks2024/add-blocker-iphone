import UIKit
import WebKit

struct FeedOptions: Equatable {
    /// Removes adverts, rather than blurring them.
    var removeAds = true
    /// Keeps LinkedIn's feed to people you follow and what your connections react to.
    var networkOnly = true
}

/// One site's web page. It stays loaded while the other tab is showing.
@MainActor
final class FeedPage: NSObject, ObservableObject {
    @Published private(set) var isLoading = true
    @Published private(set) var failed = false

    let site: Site
    let webView: WKWebView

    /// Makes the website feel like an app: no grey tap flashes, or zooming in on text boxes.
    private static let appStyle = """
    (() => {
      const style = document.createElement("style");
      style.textContent = `
        * { -webkit-tap-highlight-color: transparent; }
        input, textarea, [contenteditable] { font-size: max(16px, 1em) !important; }
        #app-upsell-container, .upsell-bottom, #blocking-upsell-modal { display: none !important; }`;
      document.documentElement.append(style);
    })();
    """

    init(site: Site, options: FeedOptions) {
        self.site = site
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        // The default store keeps you signed in, and stays on this iPhone.
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(pulledToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refresh

        setScripts(options)
        goHome()
    }

    func goHome() {
        failed = false
        webView.load(URLRequest(url: site.home))
    }

    func scrollToTop() {
        webView.scrollView.setContentOffset(.zero, animated: true)
    }

    func apply(_ options: FeedOptions) {
        setScripts(options)
        webView.reload()
    }

    @objc private func pulledToRefresh() {
        if webView.url == nil { goHome() } else { webView.reload() }
    }

    private func setScripts(_ options: FeedOptions) {
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        guard let url = Bundle.main.url(forResource: "BlurAds.user", withExtension: "js"),
              let adScript = try? String(contentsOf: url, encoding: .utf8)
        else {
            assertionFailure("BlurAds.user.js is missing from the app")
            return
        }
        let settings = "globalThis.blurAdsOptions = { remove: \(options.removeAds), "
            + "networkOnly: \(options.networkOnly), showStatus: \"start\" };\n"
        for source in [Self.appStyle, settings + adScript] {
            // A separate world, so the site's own code can't see or change these scripts.
            controller.addUserScript(WKUserScript(
                source: source, injectionTime: .atDocumentEnd,
                forMainFrameOnly: false, in: .defaultClient))
        }
    }

    private func finishedLoading(failed: Bool) {
        isLoading = false
        self.failed = failed
        webView.scrollView.refreshControl?.endRefreshing()
    }

    private func loadFailed(_ error: Error) {
        let code = (error as NSError).code
        // Cancelled, or handed to Safari by the code below: not real failures.
        if code == NSURLErrorCancelled || code == 102 {
            finishedLoading(failed: failed)
        } else {
            finishedLoading(failed: true)
        }
    }
}

extension FeedPage: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        // Frames inside a page, such as login security checks, load as normal.
        guard let url = action.request.url, action.targetFrame?.isMainFrame ?? true else {
            decisionHandler(.allow)
            return
        }
        guard site.contains(url) else {
            decisionHandler(.cancel)
            // Only web links: this ignores attempts to jump to the site's own app.
            if url.scheme == "https" || url.scheme == "http" { UIApplication.shared.open(url) }
            return
        }
        // Tapping a link to another of the site's addresses can open its real app.
        // Loading it ourselves keeps it here.
        if action.navigationType == .linkActivated, action.targetFrame != nil,
           url.host != webView.url?.host {
            decisionHandler(.cancel)
            webView.load(URLRequest(url: url))
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finishedLoading(failed: false)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loadFailed(error)
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
    ) {
        loadFailed(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

extension FeedPage: WKUIDelegate {
    /// Links that ask for a new window open in the same tab instead.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = action.request.url, site.contains(url), url.scheme == "https" {
            webView.load(URLRequest(url: url))
        }
        return nil
    }
}
