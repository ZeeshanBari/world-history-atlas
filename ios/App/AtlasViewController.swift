import OSLog
import SafariServices
import UIKit
import WebKit

let log = Logger(subsystem: "com.zeeshanbari.historyatlas", category: "app")

/// Shows the atlas page from the app's own files, and gives it the voice, touch feedback and storage of the phone.
final class AtlasViewController: UIViewController {
    private let store = ProgressStore()
    private let content = AtlasContent()
    private let voice = Voice()
    private let tap = UIImpactFeedbackGenerator(style: .light)
    private let tick = UISelectionFeedbackGenerator()

    private var web: WKWebView!
    private let cover = UIView()
    private var isReady = false
    private var watchdog: Task<Void, Never>?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "LaunchBackground")

        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(content, forURLScheme: AtlasContent.scheme)
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(WeakHandler(self), name: "app")

        web = WKWebView(frame: view.bounds, configuration: config)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.bounces = false
        web.allowsLinkPreview = false
        web.accessibilityIdentifier = "atlas"
        #if DEBUG
        web.isInspectable = true
        #endif
        view.addSubview(web)
        addCover()

        voice.onEnd = { [weak self] id, finished in
            self?.web.evaluateJavaScript("window.__spoken && window.__spoken(\(id), \(finished))")
        }
        load()
        Task { await content.refresh() }
    }

    private func load() {
        isReady = false
        installScripts()
        log.notice("load")
        web.load(URLRequest(url: AtlasContent.home))
        watchdog?.cancel()
        watchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(25))
            guard !Task.isCancelled, let self, !self.isReady, self.content.isUsingDownload else { return }
            // The downloaded atlas did not start. Go back to the one inside the app.
            self.content.rejectDownload()
            self.load()
        }
    }

    /// The saved progress goes into the page before any of its own code runs.
    private func installScripts() {
        let controller = web.configuration.userContentController
        controller.removeAllUserScripts()
        let saved = (try? JSONSerialization.data(withJSONObject: ["saved": store.all])) ?? Data("{}".utf8)
        let boot = "window.__BOOT = \(String(decoding: saved, as: UTF8.self));\n"
        controller.addUserScript(WKUserScript(source: boot + content.script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    // MARK: Start screen

    private func addCover() {
        cover.frame = view.bounds
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = UIColor(named: "LaunchBackground")
        let title = UILabel()
        title.text = "World History Atlas"
        title.font = .systemFont(ofSize: 24, weight: .bold)
        title.textColor = .label
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.startAnimating()
        let stack = UIStackView(arrangedSubviews: [title, spinner])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
        ])
        view.addSubview(cover)
    }

    private func atlasIsOnScreen() {
        isReady = true
        watchdog?.cancel()
        guard !cover.isHidden else { return }
        UIView.animate(withDuration: 0.3, animations: { self.cover.alpha = 0 }, completion: { _ in self.cover.isHidden = true })
    }

    // MARK: Messages from the page

    fileprivate func receive(_ body: Any) {
        guard let message = body as? [String: Any], let type = message["type"] as? String else { return }
        switch type {
        case "mark":
            log.notice("page: \(message["name"] as? String ?? "", privacy: .public) at \(message["ms"] as? Double ?? -1) ms")
        case "ready":
            log.notice("ready")
            atlasIsOnScreen()
        case "save":
            if let key = message["key"] as? String, let value = message["value"] as? String { store.save(value, for: key) }
        case "speak":
            if let id = message["id"] as? Int, let text = message["text"] as? String {
                voice.speak(text, id: id, rate: message["rate"] as? Double ?? 1)
            }
        case "hush":
            voice.stop()
        case "haptic":
            if message["kind"] as? String == "tick" { tick.selectionChanged() } else { tap.impactOccurred(intensity: 0.6) }
        default:
            break
        }
    }

    private func open(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return }
        voice.stop()
        present(SFSafariViewController(url: url), animated: true)
    }
}

extension AtlasViewController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { log.notice("commit") }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { log.error("fail \(error)") }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) { log.error("fail early \(error)") }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if url.scheme == AtlasContent.scheme || url.scheme == "about" { return .allow }
        // With no target frame, the page asks for a new window, and createWebViewWith opens it.
        if action.targetFrame?.isMainFrame == true { open(url); return .cancel }
        return action.targetFrame == nil ? .allow : .cancel
    }

    /// A link that asks for a new tab, such as Wikipedia, opens in a Safari sheet on top of the atlas.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url { open(url) }
        return nil
    }

    /// iOS can stop the page to free memory. The year and the view are in the saved progress, so a reload brings them back.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        log.error("the page process stopped")
        voice.stop()
        load()
    }
}

/// The web view keeps its message handler, so a weak link stops a retain cycle.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    private weak var target: AtlasViewController?
    init(_ target: AtlasViewController) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.receive(message.body)
    }
}
