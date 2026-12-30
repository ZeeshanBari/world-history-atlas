import Foundation
import WebKit

/// Gives the web view its files. The atlas inside the app always works with no network.
/// When there is a newer atlas on the public page, the app downloads it and shows it at the next start.
@MainActor
final class AtlasContent: NSObject, WKURLSchemeHandler {
    static let scheme = "atlas"
    static let home = URL(string: "atlas://app/index.html")!
    private static let remote = URL(string: "https://zeeshanbari.github.io/world-history-atlas/index.html")!

    private let defaults = UserDefaults.standard
    private let downloaded: URL
    private(set) var isUsingDownload = false

    override init() {
        let folder = URL.applicationSupportDirectory.appending(path: "Atlas", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        downloaded = folder.appending(path: "index.html")
        super.init()
        // A new version of the app has its own, newer atlas.
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        if defaults.string(forKey: "atlas.build") != build {
            try? FileManager.default.removeItem(at: downloaded)
            defaults.removeObject(forKey: "atlas.etag")
            defaults.removeObject(forKey: "atlas.badEtag")
            defaults.set(build, forKey: "atlas.build")
        }
    }

    var script: String {
        Self.bundled("app.js").map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    private static func bundled(_ name: String) -> Data? {
        Bundle.main.url(forResource: name, withExtension: nil).flatMap { try? Data(contentsOf: $0) }
    }

    // MARK: Files for the web view

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let name = url.lastPathComponent
        guard let data = name == "index.html" ? page() : Self.bundled(name) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let type = switch url.pathExtension {
        case "html": "text/html; charset=utf-8"
        case "css": "text/css; charset=utf-8"
        case "woff2": "font/woff2"
        default: "application/octet-stream"
        }
        let headers = ["Content-Type": type, "Content-Length": "\(data.count)", "Cache-Control": "no-store"]
        task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
        task.didReceive(data)
        task.didFinish()
        log.notice("served \(name, privacy: .public), \(data.count) bytes, download \(self.isUsingDownload)")
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

    private func page() -> Data? {
        if let data = try? Data(contentsOf: downloaded), Self.isAtlas(data) {
            isUsingDownload = true
            return Self.prepare(data)
        }
        isUsingDownload = false
        return Self.bundled("index.html").map(Self.prepare)
    }

    /// The page gets its fonts from Google. In the app they come from the app's own files, so the page never waits for the network.
    private static func prepare(_ data: Data) -> Data {
        guard let end = data.range(of: Data("</head>".utf8)) else { return data }
        var head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
        head = head.replacing(/<link[^>]*fonts\.g(oogleapis|static)\.com[^>]*>/, with: "")
        head = head.replacing("viewport-fit=cover", with: "viewport-fit=cover, maximum-scale=1, user-scalable=no")
        head += #"<link rel="stylesheet" href="/app.css">"#
        return Data(head.utf8) + data[end.lowerBound...]
    }

    // MARK: Updates

    static func isAtlas(_ data: Data) -> Bool {
        data.count > 1_000_000
            && data.range(of: Data(#"<script id="geo""#.utf8)) != nil
            && data.suffix(200).range(of: Data("</html>".utf8)) != nil
    }

    func refresh() async {
        var request = URLRequest(url: Self.remote, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
        if let etag = defaults.string(forKey: "atlas.etag") { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let etag = http.value(forHTTPHeaderField: "ETag"),
              etag != defaults.string(forKey: "atlas.badEtag"),
              Self.isAtlas(data) else { return }
        // The atlas inside the app can be newer than the page for a few minutes, or the same.
        if data == Self.bundled("index.html") {
            try? FileManager.default.removeItem(at: downloaded)
        } else {
            guard (try? data.write(to: downloaded, options: .atomic)) != nil else { return }
        }
        defaults.set(etag, forKey: "atlas.etag")
    }

    func rejectDownload() {
        try? FileManager.default.removeItem(at: downloaded)
        defaults.set(defaults.string(forKey: "atlas.etag"), forKey: "atlas.badEtag")
        defaults.removeObject(forKey: "atlas.etag")
    }
}
