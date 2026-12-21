import InkDeskCore
import SwiftUI
import WebKit

struct EPUBWebView: NSViewRepresentable {
    let directory: URL
    let spine: Int
    let cfi: String
    let size: Double
    let update: (Int, String) -> Void
    let failure: () -> Void
    @Binding var busy: Bool
    @Binding var request: String
    final class Bridge: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var source: EPUBWebView
        var size: Double
        weak var view: WKWebView?
        var ready = false, active = true
        var timer: Task<Void, Never>?
        init(_ parent: EPUBWebView) {
            source = parent
            size = parent.size
        }
        @MainActor func fail() {
            if active {
                active = false
                timer?.cancel()
                source.failure()
            }
        }
        @MainActor func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { fail() }
        @MainActor func webView(
            _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            guard let u = action.request.url, ["about", "blob", "data"].contains(u.scheme) else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
        @MainActor func userContentController(
            _ userContentController: WKUserContentController, didReceive msg: WKScriptMessage
        ) {
            guard active, msg.frameInfo.isMainFrame, let m = msg.body as? [String: Any] else { return }
            switch m["type"] as? String {
            case "boot":
                let archive = source.directory.appendingPathComponent("original.epub")
                let dest = source.spine
                Task { [weak self] in
                    do {
                        let encoded = try await Task.detached {
                            try Data(contentsOf: archive).base64EncodedString()
                        }.value
                        guard let self, self.active, let view = self.view else { return }
                        view.callAsyncJavaScript(
                            "return await window.startBook(payload,spot,spine,points)",
                            arguments: [
                                "payload": encoded, "spot": self.source.cfi, "spine": dest,
                                "points": self.size,
                            ], in: nil, in: .page
                        ) { r in if case .failure = r { self.fail() } }
                    } catch { self?.fail() }
                }
            case "location":
                guard let n = m["index"] as? Int, let loc = m["cfi"] as? String, loc.hasPrefix("epubcfi("),
                    loc.count < 4096
                else { return }
                ready = true
                timer?.cancel()
                source.busy = false
                source.update(n, loc)
            case "error": fail()
            default: break
            }
        }
    }
    func makeCoordinator() -> Bridge { Bridge(self) }
    func makeNSView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        let bridge = context.coordinator
        cfg.userContentController.add(bridge, name: "ink")
        let view = WKWebView(frame: .zero, configuration: cfg)
        view.navigationDelegate = bridge
        bridge.view = view
        bridge.timer = Task { [weak bridge] in
            try? await Task.sleep(for: .seconds(35))
            if !Task.isCancelled { bridge?.fail() }
        }
        guard let scripts = try? ReaderRuntime.scripts() else {
            Task { bridge.fail() }
            return view
        }
        let control = cfg.userContentController
        for code in scripts {
            control.addUserScript(
                WKUserScript(source: code, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        view.loadHTMLString(
            """
            <!DOCTYPE html><html><head><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'none'; img-src data: blob:; style-src 'unsafe-inline' blob: data:; font-src blob: data:; frame-src 'self' blob: data: about:; connect-src 'none'; base-uri 'none'; form-action 'none'"><style>html,body,#pages{height:100%;width:100%;padding:0;margin:0;overflow:hidden}</style></head><body><div id="pages"></div></body></html>
            """, baseURL: nil)
        return view
    }
    func updateNSView(_ view: WKWebView, context: Context) {
        let bridge = context.coordinator
        bridge.source = self
        guard bridge.active && bridge.ready else { return }
        if size != bridge.size {
            bridge.size = size
            view.evaluateJavaScript("window.setPoints(\(Int(size)))")
        }
        if !request.isEmpty {
            let op = request
            Task { @MainActor in
                guard bridge.active, self.request == op else { return }
                self.request = ""
                view.callAsyncJavaScript(
                    "return await window.moveBook(op)", arguments: ["op": op], in: nil, in: .page
                ) { r in if case .failure = r { bridge.fail() } }
            }
        }
    }
    static func dismantleNSView(_ view: WKWebView, coordinator: Bridge) {
        coordinator.active = false
        coordinator.timer?.cancel()
        view.configuration.userContentController.removeScriptMessageHandler(forName: "ink")
        view.stopLoading()
    }
}
