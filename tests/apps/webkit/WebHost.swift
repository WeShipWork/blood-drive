// Donor WebKit: a plain window with one web view, for the test page. It also writes the events that reach the app itself.
import AppKit
import WebKit

final class WebHost: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    let url: URL, title: String, at: (Double, Double), size: (Double, Double), activate: Bool
    var window: NSWindow!, web: WKWebView!
    /// The windows that the page opened.
    private(set) var extras: [NSWindow] = []
    /// The unit tests put nothing on the screen.
    var present: (NSWindow, Bool) -> Void = { show($0, activate: $1) }
    init(url: URL, title: String, at: (Double, Double), size: (Double, Double), activate: Bool) {
        self.url = url; self.title = title; self.at = at; self.size = size; self.activate = activate
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        let bar = NSMenu(); [appMenu("Donor WebKit"), editMenu()].forEach { bar.addItem($0) }; NSApp.mainMenu = bar
        WindowNotes.shared.start()
        makeWindow()
        present(window, activate)
        web.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
        log.note("app", "ready", Fields([("window", window.title), ("window_id", windowID(window)), ("frame", frameList(window))]))
    }

    func makeWindow() {
        window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
        window.title = title; window.isReleasedWhenClosed = false; window.isRestorable = false; window.tabbingMode = .disallowed
        window.setFrame(appKitFrame(at: at, size: size, screenHeight: screenHeight()), display: false)
        let config = WKWebViewConfiguration(); config.websiteDataStore = .nonPersistent()
        web = fill(window, config)
    }

    private func fill(_ window: NSWindow, _ config: WKWebViewConfiguration) -> WKWebView {
        let web = WKWebView(frame: window.contentLayoutRect, configuration: config)
        web.navigationDelegate = self; web.uiDelegate = self
        window.contentView = web
        Kit.shared.name(web, "web")
        return web
    }

    /// WebKit does not know where a window is until its app says so. Without this, the page gets the outer size 0
    /// and the window place 0,0, and each point that it logs is wrong. The name is not in the public headers,
    /// so the unit test holds it: it reads the place of the window in the page.
    @objc(_webView:getWindowFrameWithCompletionHandler:)
    func webView(_ w: WKWebView, windowFrame done: @escaping (CGRect) -> Void) { done(w.window?.frame ?? .zero) }

    /// window.open: a second window. WebKit loads the address into the view that it gets here.
    func webView(_ w: WKWebView, createWebViewWith config: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        let extra = NSWindow(contentRect: NSRect(x: 0, y: 0, width: f.width?.doubleValue ?? 360, height: f.height?.doubleValue ?? 200),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
        extra.isReleasedWhenClosed = false; extra.isRestorable = false; extra.tabbingMode = .disallowed; extra.delegate = self
        extra.setFrame(appKitFrame(at: (at.0 + 60, at.1 + 60), size: (extra.frame.width, extra.frame.height), screenHeight: screenHeight()), display: false)
        extras.append(extra)
        let view = fill(extra, config)
        present(extra, false)
        return view
    }
    func webViewDidClose(_ w: WKWebView) { if let extra = w.window, extra !== window { extra.close() } }
    func windowWillClose(_ n: Notification) { extras.removeAll { $0 === n.object as? NSWindow } }

    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        if let extra = w.window, extra !== window { extra.title = w.title ?? "" }
        log.note("app", "loaded", Fields([("urls", [w.url?.absoluteString ?? ""])]))
    }
    func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { failed(e) }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { failed(e) }
    private func failed(_ e: Error) { log.note("app", "load_failed", Fields([("error", e.localizedDescription)])) }

    // Without these three, WebKit drops alert(), confirm() and the file field without a word.
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping () -> Void) {
        let a = NSAlert(); a.messageText = m; a.beginSheetModal(for: w.window ?? window) { _ in done() }
    }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = m; a.addButton(withTitle: "OK"); a.addButton(withTitle: "Cancel")
        a.beginSheetModal(for: w.window ?? window) { done($0 == .alertFirstButtonReturn) }
    }
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping ([URL]?) -> Void) {
        let o = NSOpenPanel(); o.allowsMultipleSelection = p.allowsMultipleSelection
        o.beginSheetModal(for: w.window ?? window) { done($0 == .OK ? o.urls : nil) }
    }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
