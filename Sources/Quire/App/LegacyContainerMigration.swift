// Quire used to run in the App Sandbox, so its library and preferences live inside
// ~/Library/Containers/com.quire.Quire. Without the sandbox (needed so the assistant can
// run the author's own Claude Code), the same APIs resolve to the real ~/Library — this
// carries the old data over, once, before anything reads it.

import Foundation

enum LegacyContainerMigration {
    static func run(fileManager: FileManager = .default, defaults: UserDefaults = .standard) {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let home = fileManager.homeDirectoryForCurrentUser
        let container = home.appendingPathComponent("Library/Containers/\(bundleID)/Data/Library")
        let library = home.appendingPathComponent("Library")
        guard container.path != library.path, fileManager.fileExists(atPath: container.path) else { return }
        migrateDocuments(from: container, to: library, fileManager: fileManager)
        migratePreferences(from: container, bundleID: bundleID, defaults: defaults)
    }

    /// Copies (never moves) the container's library when the new location holds no
    /// documents yet. The container copy stays behind as a backup.
    private static func migrateDocuments(from container: URL, to library: URL, fileManager: FileManager) {
        let old = container.appendingPathComponent("Application Support/Quire")
        let new = library.appendingPathComponent("Application Support/Quire")
        let oldDocuments = old.appendingPathComponent("Documents")
        let newDocuments = new.appendingPathComponent("Documents")
        guard hasDocuments(at: oldDocuments, fileManager), !hasDocuments(at: newDocuments, fileManager) else { return }
        do {
            try fileManager.createDirectory(at: new, withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: newDocuments.path) { try fileManager.removeItem(at: newDocuments) }
            try fileManager.copyItem(at: oldDocuments, to: newDocuments)
        } catch {
            NSLog("Quire: couldn't copy the library out of the sandbox container: \(error)")
        }
    }

    private static func hasDocuments(at directory: URL, _ fileManager: FileManager) -> Bool {
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.contains("index.json") || names.contains { $0.hasSuffix(".md") }
    }

    /// Engine choice, panel sizes and the like: copied key by key, never over a value the
    /// unsandboxed app already has.
    private static func migratePreferences(from container: URL, bundleID: String, defaults: UserDefaults) {
        let marker = "migration.sandboxPreferences"
        guard !defaults.bool(forKey: marker) else { return }
        let plist = container.appendingPathComponent("Preferences/\(bundleID).plist")
        if let old = NSDictionary(contentsOf: plist) as? [String: Any] {
            for (key, value) in old where defaults.object(forKey: key) == nil {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: marker)
    }
}
