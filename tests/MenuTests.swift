// Tests the menu app's pure logic: parseHotkey and createDefaultSettingsIfMissing. Built by tests/menu.test.sh.
import Carbon.HIToolbox
import Foundation

@main
enum MenuTests {
    static func main() {
        var failures = 0
        func check<Value: Equatable>(_ name: String, _ actual: Value?, _ expected: Value?) {
            if actual == expected {
                print("ok   \(name)")
            } else {
                print("FAIL \(name): expected \(String(describing: expected)), got \(String(describing: actual))")
                failures += 1
            }
        }
        let controlOption = UInt32(controlKey | optionKey)
        check(
            "default is ⌃⌥S", parseHotkey(defaultHotkeyText),
            Hotkey(keyCode: UInt32(kVK_ANSI_S), modifiers: controlOption, display: "⌃⌥S"))
        check("aliases and case", parseHotkey("Control + Option + r"), parseHotkey("ctrl+opt+R"))
        check("digit key", parseHotkey("cmd+shift+5")?.display, "⇧⌘5")
        check("display order is fixed", parseHotkey("cmd+ctrl+P")?.display, "⌃⌘P")
        check("no modifier is rejected", parseHotkey("R"), nil)
        check("shift only is rejected", parseHotkey("shift+R"), nil)
        check("unknown modifier is rejected", parseHotkey("hyper+R"), nil)
        check("multi-character key is rejected", parseHotkey("ctrl+F5"), nil)
        check("punctuation key is rejected", parseHotkey("ctrl+;"), nil)

        let folder = NSTemporaryDirectory() + "pdf-readaloud-test-\(getpid())/nested"
        let path = folder + "/settings.json"
        check("creates missing file", createDefaultSettingsIfMissing(at: path), nil)
        let created =
            (try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path)))) as? [String: Any]
        check("default hotkey written", created?["hotkey"] as? String, defaultHotkeyText)
        check("default speed written", created?["wordsPerMinute"] as? Int, defaultWordsPerMinute)
        try? Data(#"{"wordsPerMinute": 240}"#.utf8).write(to: URL(fileURLWithPath: path))
        check("existing file is left alone", createDefaultSettingsIfMissing(at: path), nil)
        check("existing contents kept", try? String(contentsOfFile: path, encoding: .utf8), #"{"wordsPerMinute": 240}"#)
        check(
            "unwritable location reports an error",
            createDefaultSettingsIfMissing(at: "/System/pdf-readaloud/settings.json") != nil, true)
        try? FileManager.default.removeItem(atPath: (folder as NSString).deletingLastPathComponent)
        exit(failures == 0 ? 0 : 1)
    }
}
