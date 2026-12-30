import Foundation

/// A second copy of the page's saved progress. It is part of the iPhone backup, and it stays if iOS clears the web storage.
final class ProgressStore {
    private let file: URL
    private(set) var all: [String: String]

    init() {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        file = URL.applicationSupportDirectory.appending(path: "progress.json")
        all = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))) ?? [:]
    }

    func save(_ value: String, for key: String) {
        guard all[key] != value else { return }
        all[key] = value
        if let data = try? JSONEncoder().encode(all) { try? data.write(to: file, options: .atomic) }
    }
}
