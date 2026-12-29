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
    // lazy = made when first shown. PalcoApp's properties exist before the app finishes launching, and a web view
    // made that early crashes on the first touch (UIGestureRecognizer _delayTouchesForEvent, built with Xcode 26).
    private(set) lazy var view: WKWebView = {
        let v = WKWebView()
        v.allowsBackForwardNavigationGestures = true
        v.isOpaque = false
        v.backgroundColor = UIColor(red: 0.06, green: 0.11, blue: 0.08, alpha: 1)
        v.navigationDelegate = self
        v.uiDelegate = self
        v.load(URLRequest(url: home))
        return v
    }()

    // Same page with another #route navigates in place; a cold start loads the page with the route.
    func open(_ url: URL) { view.load(URLRequest(url: url)) }

    // Without signal iOS leaves the screen blank and never tries again: say so and keep retrying.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { retry(webView, error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { retry(webView, error) }
    private func retry(_ webView: WKWebView, _ error: Error) {
        let e = error as NSError
        if e.code == NSURLErrorCancelled || e.code == 102 { return } // replaced by a newer load, or a link sent to Safari
        if webView.url == nil {
            webView.loadHTMLString("""
                <meta name="viewport" content="width=device-width"><body style="background:#0c1310;color:#fff;font:17px system-ui;text-align:center;padding-top:45vh">
                Sin conexión. Reintentando…
                """, baseURL: nil)
        }
        let url = e.userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? home
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { webView.load(URLRequest(url: url)) }
    }

    // iOS kills the page of an app left in the background to free memory; without this it comes back blank.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.load(URLRequest(url: webView.url ?? home)) }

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
