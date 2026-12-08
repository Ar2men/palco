import SwiftUI
import WebKit

// The app is Palco itself (the GitHub Pages PWA) in a web view; the native part is the widget.
let home = URL(string: "https://ar2men.github.io/palco/")!

@main
struct PalcoApp: App {
    private let browser = Browser()
    var body: some Scene {
        WindowGroup {
            WebView(browser: browser)
                .ignoresSafeArea() // the page pads itself with env(safe-area-inset-*)
                .onOpenURL { browser.open(deepLink($0)) }
        }
    }
}

/// palco://partido/<liga>/<id> (from the widget) -> Palco's own route #/partido/<liga>/<id>.
func deepLink(_ url: URL) -> URL {
    guard url.scheme == "palco", let host = url.host else { return home }
    return URL(string: "#/\(host)\(url.path)", relativeTo: home)?.absoluteURL ?? home
}

final class Browser: NSObject, WKNavigationDelegate, WKUIDelegate {
    let view: WKWebView = {
        let v = WKWebView()
        v.allowsBackForwardNavigationGestures = true
        v.isOpaque = false
        v.backgroundColor = UIColor(red: 0.06, green: 0.11, blue: 0.08, alpha: 1)
        return v
    }()

    override init() {
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.load(URLRequest(url: home))
    }

    // Same page with another #route navigates in place; a cold start loads the page with the route.
    func open(_ url: URL) { view.load(URLRequest(url: url)) }

    // Links off Palco (ESPN, maps, etc.) open in Safari instead of replacing the app.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = action.request.url, action.navigationType == .linkActivated, url.host != home.host {
            UIApplication.shared.open(url)
            return decisionHandler(.cancel)
        }
        decisionHandler(.allow)
    }

    // target="_blank" / window.open: WKWebView ignores them unless handled here.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url { UIApplication.shared.open(url) }
        return nil
    }
}

struct WebView: UIViewRepresentable {
    let browser: Browser
    func makeUIView(context: Context) -> WKWebView { browser.view }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
