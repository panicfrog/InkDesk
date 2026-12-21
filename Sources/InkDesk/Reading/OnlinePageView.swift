import InkDeskCore
import SwiftUI
import WebKit

struct OnlinePageView: NSViewRepresentable {
    let title: Reading
    @Binding var error: Bool
    @Binding var busy: Bool
    var size: Double
    final class Delegate: NSObject, WKNavigationDelegate {
        let owner: OnlinePageView
        init(_ page: OnlinePageView) { owner = page }
        func webView(
            _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            guard let u = action.request.url, u.scheme == "https" else {
                decisionHandler(.cancel)
                return
            }
            if action.navigationType == .linkActivated && u.host != URL(string: owner.title.link)?.host {
                NSWorkspace.shared.open(u)
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            owner.busy = false
            if !owner.title.anchor.isEmpty {
                let cfg = WKFindConfiguration()
                cfg.caseSensitive = false
                webView.find(owner.title.anchor, configuration: cfg) { _ in }
            }
        }
        func webView(
            _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            if (error as NSError).code != NSURLErrorCancelled {
                owner.error = true
                owner.busy = false
            }
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            owner.error = true
            owner.busy = false
        }
    }
    func makeCoordinator() -> Delegate { Delegate(self) }
    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        let v = WKWebView(frame: .zero, configuration: config)
        v.navigationDelegate = context.coordinator
        v.allowsBackForwardNavigationGestures = true
        if let u = URL(string: title.link) { v.load(URLRequest(url: u, timeoutInterval: 24)) }
        return v
    }
    func updateNSView(_ view: WKWebView, context: Context) {
        if view.pageZoom != size / 18 { view.pageZoom = size / 18 }
    }
}
