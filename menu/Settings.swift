// Default settings, and the settings.json written when none exists so users can see what to change.
import Foundation

let defaultWordsPerMinute = 190  // matches DEFAULT_WORDS_PER_MINUTE in pdf-readaloud-reader.js

/// Writes settings.json with the defaults if it's missing. Never touches an existing file.
/// Returns an error message to log, or nil when nothing went wrong.
func createDefaultSettingsIfMissing(at path: String) -> String? {
    guard !FileManager.default.fileExists(atPath: path) else { return nil }
    let defaults: [String: Any] = ["hotkey": defaultHotkeyText, "wordsPerMinute": defaultWordsPerMinute]
    do {
        let folder = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let data = try JSONSerialization.data(withJSONObject: defaults, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: URL(fileURLWithPath: path), options: .withoutOverwriting)
        return nil
    } catch {
        return "could not create \(path): \(error.localizedDescription)"
    }
}
