// Menu bar app for pdf-readaloud: global hotkey, reading status, start/stop, paragraph and page jumps, speed,
// open at login, and a pause when the screen sleeps. It launches the reader itself, so the reader runs under this
// app's Accessibility permission.
import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ServiceManagement

let home = FileManager.default.homeDirectoryForCurrentUser.path
let supportDir = "\(home)/Library/Application Support/pdf-readaloud"
let pidFile = "\(supportDir)/reader.pid"
let bookmarksFile = "\(supportDir)/bookmarks.json"
let settingsFile = "\(supportDir)/settings.json"
// The scripts sit next to this app in the install folder (a source build or Homebrew's libexec).
let installDir = Bundle.main.bundleURL.deletingLastPathComponent()
let toggleScript = installDir.appendingPathComponent("toggle.sh").path
let speedScript = installDir.appendingPathComponent("speed.sh").path  // owns the speed limits

struct Bookmark {
    let path: String
    var page: Int
    var paragraph: Int
    let label: String?
    let name: String?
    let updated: Double
}

func runProcess(_ executable: String, _ arguments: [String]) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    do {
        try process.run()
        process.waitUntilExit()
    } catch {
        NSLog("ReadAloudMenu: failed to run \(executable): \(error)")
    }
}

// macOS attributes the reader to this app, so this app is what needs Accessibility permission.
func hasAccessibilityPermission() -> Bool {
    AXIsProcessTrusted()
}

// macOS only shows its permission prompt when the app has no entry in the Accessibility list. A rebuild or
// upgrade gives this locally signed app a new identity, leaving an entry that looks enabled but no longer
// matches. Clearing this app's own entry first lets the prompt appear, so the user only has to switch it on.
func requestAccessibilityPermission() {
    if hasAccessibilityPermission() { return }
    if let bundleID = Bundle.main.bundleIdentifier {
        runProcess("/usr/bin/tccutil", ["reset", "Accessibility", bundleID])
    }
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(options)
}

func readerIsRunning() -> Bool {
    guard let pidText = try? String(contentsOfFile: pidFile, encoding: .utf8),
        let pid = Int32(pidText.trimmingCharacters(in: .whitespacesAndNewlines))
    else { return false }
    let check = Process()
    let output = Pipe()
    check.executableURL = URL(fileURLWithPath: "/bin/ps")
    check.arguments = ["-o", "args=", "-p", String(pid)]
    check.standardOutput = output
    do { try check.run() } catch { return false }
    check.waitUntilExit()
    let args = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    return args.contains("pdf-readaloud-reader.js")
}

// Same stop as toggle.sh, without its log line. The reader leads its own process group,
// so signalling the group ends its shell and `say` too, and no other app's speech.
func stopReaderQuietly() {
    guard let pidText = try? String(contentsOfFile: pidFile, encoding: .utf8),
        let pid = Int32(pidText.trimmingCharacters(in: .whitespacesAndNewlines))
    else { return }
    if killpg(pid, SIGTERM) != 0 {
        NSLog("ReadAloudMenu: failed to stop reader group \(pid): errno \(errno)")
    }
    try? FileManager.default.removeItem(atPath: pidFile)
}

func loadSettings() -> [String: Any] {
    guard let data = FileManager.default.contents(atPath: settingsFile),
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return [:] }
    return json
}

func currentWordsPerMinute() -> Int {
    loadSettings()["wordsPerMinute"] as? Int ?? defaultWordsPerMinute
}

// Called by the Carbon hotkey handler, which can't capture context.
var hotkeyAction: (() -> Void)?

/// Registers the hotkey from settings.json (or the default). Returns what to show in the menu.
func registerHotkey() -> String {
    let text = loadSettings()["hotkey"] as? String ?? defaultHotkeyText
    guard let hotkey = parseHotkey(text) else {
        appendToLog("hotkey \"\(text)\" in settings.json is not valid; use e.g. \"\(defaultHotkeyText)\"")
        return "Hotkey setting \"\(text)\" is not valid"
    }
    var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
        GetApplicationEventTarget(),
        { _, _, _ in
            hotkeyAction?()
            return noErr
        }, 1, &eventType, nil, nil)
    var reference: EventHotKeyRef?
    let hotkeyID = EventHotKeyID(signature: OSType(0x5052_4441), id: 1)  // "PRDA"
    let status = RegisterEventHotKey(
        hotkey.keyCode, hotkey.modifiers, hotkeyID, GetApplicationEventTarget(), 0, &reference)
    guard status == noErr else {
        appendToLog("hotkey \(hotkey.display) unavailable (status \(status)); another app may be using it")
        return "Hotkey \(hotkey.display) unavailable"
    }
    return "Hotkey \(hotkey.display)"
}

func appendToLog(_ message: String) {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let line = "\(formatter.string(from: Date())) \(message)\n"
    let url = URL(fileURLWithPath: "\(home)/Library/Logs/pdf-readaloud.log")
    if !FileManager.default.fileExists(atPath: url.path) {
        FileManager.default.createFile(atPath: url.path, contents: nil)
    }
    do {
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(line.utf8))
    } catch {
        NSLog("ReadAloudMenu: failed to write log: \(error)")
    }
}

func loadBookmarks() -> [String: [String: Any]] {
    guard let data = FileManager.default.contents(atPath: bookmarksFile),
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]]
    else { return [:] }
    return json
}

func latestBookmark() -> Bookmark? {
    loadBookmarks().compactMap { path, value -> Bookmark? in
        guard let page = value["page"] as? Int, let paragraph = value["paragraph"] as? Int else { return nil }
        return Bookmark(
            path: path, page: page, paragraph: paragraph,
            label: value["label"] as? String, name: value["name"] as? String,
            updated: value["updated"] as? Double ?? 0)
    }.max { $0.updated < $1.updated }
}

func save(_ bookmark: Bookmark) {
    var all = loadBookmarks()
    var entry = all[bookmark.path] ?? [:]
    entry["page"] = bookmark.page
    entry["paragraph"] = bookmark.paragraph
    all[bookmark.path] = entry
    do {
        let data = try JSONSerialization.data(withJSONObject: all, options: [.prettyPrinted])
        try data.write(to: URL(fileURLWithPath: bookmarksFile), options: .atomic)
    } catch {
        NSLog("ReadAloudMenu: failed to save bookmark: \(error)")
    }
}

final class MenuController: NSObject, NSMenuDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let toggleItem = NSMenuItem(title: "", action: #selector(toggle), keyEquivalent: "")
    let hotkeyLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let permissionItem = NSMenuItem(
        title: "Allow Accessibility…", action: #selector(requestPermission), keyEquivalent: "")
    let loginItem = NSMenuItem(title: "Open at login", action: #selector(toggleOpenAtLogin), keyEquivalent: "")
    let settingsItem = NSMenuItem(title: "Open settings file", action: #selector(openSettings), keyEquivalent: "")
    let fasterItem = NSMenuItem(title: "", action: #selector(faster), keyEquivalent: "")
    let slowerItem = NSMenuItem(title: "", action: #selector(slower), keyEquivalent: "")

    override init() {
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        menu.addItem(statusLine)
        hotkeyLine.isEnabled = false
        menu.addItem(hotkeyLine)
        permissionItem.target = self
        menu.addItem(permissionItem)
        menu.addItem(.separator())
        for item in [
            toggleItem,
            NSMenuItem(title: "Previous paragraph", action: #selector(previousParagraph), keyEquivalent: ""),
            NSMenuItem(title: "Next paragraph", action: #selector(nextParagraph), keyEquivalent: ""),
            NSMenuItem(title: "Restart this page", action: #selector(restartPage), keyEquivalent: ""),
            NSMenuItem(title: "Previous page", action: #selector(previousPage), keyEquivalent: ""),
            NSMenuItem(title: "Next page", action: #selector(nextPage), keyEquivalent: ""),
        ] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for item in [fasterItem, slowerItem] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for item in [loginItem, settingsItem] {
            item.target = self
            menu.addItem(item)
        }
        let quitItem = NSMenuItem(title: "Stop reading and quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        statusItem.menu = menu
        if let problem = createDefaultSettingsIfMissing(at: settingsFile) { appendToLog(problem) }
        hotkeyLine.title = registerHotkey()
        hotkeyAction = { [weak self] in self?.toggle() }
        requestAccessibilityPermission()
        refresh()
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(screenDidSleep),
            name: NSWorkspace.screensDidSleepNotification, object: nil)
    }

    // Pauses rather than resuming on wake: a wake can come from a notification or a brushed trackpad.
    @objc func screenDidSleep() {
        guard readerIsRunning() else { return }
        stopReaderQuietly()
        appendToLog("paused: screen went to sleep")
        refresh()
    }

    func menuWillOpen(_ menu: NSMenu) { refresh() }

    func refresh() {
        let allowed = hasAccessibilityPermission()
        permissionItem.isHidden = allowed
        toggleItem.isEnabled = allowed
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        let running = readerIsRunning()
        statusItem.button?.image = NSImage(
            systemSymbolName: running ? "speaker.wave.2.fill" : "book.closed",
            accessibilityDescription: running ? "Reading" : "Not reading")
        toggleItem.title = running ? "Stop reading" : "Start / resume reading"
        let speed = currentWordsPerMinute()
        fasterItem.title = "Faster (now \(speed) wpm)"
        slowerItem.title = "Slower (now \(speed) wpm)"
        guard allowed else {
            statusLine.title = "Needs Accessibility permission to read Preview"
            return
        }
        guard let bookmark = latestBookmark() else {
            statusLine.title = running ? "Reading" : "Nothing read yet"
            return
        }
        let book = (bookmark.name ?? (bookmark.path as NSString).lastPathComponent)
        let shortBook = book.count > 32 ? String(book.prefix(31)) + "…" : book
        let page = bookmark.label ?? String(bookmark.page + 1)
        statusLine.title = "\(running ? "Reading" : "Stopped") · \(shortBook) · p. \(page), ¶ \(bookmark.paragraph + 1)"
    }

    @objc func toggle() {
        guard hasAccessibilityPermission() else {
            requestAccessibilityPermission()
            return
        }
        runProcess("/bin/bash", [toggleScript])
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.refresh() }
    }

    @objc func requestPermission() {
        requestAccessibilityPermission()
        refresh()
    }

    // Hotkey changes apply after restarting the app; the speed applies from the next paragraph.
    @objc func openSettings() {
        if let problem = createDefaultSettingsIfMissing(at: settingsFile) { appendToLog(problem) }
        NSWorkspace.shared.open(URL(fileURLWithPath: settingsFile))
    }

    @objc func toggleOpenAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            appendToLog("open at login could not be changed: \(error.localizedDescription)")
            let alert = NSAlert()
            alert.messageText = "Open at login could not be changed"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        refresh()
    }

    @objc func faster() {
        runProcess("/bin/bash", [speedScript, "faster"])
        refresh()
    }

    @objc func slower() {
        runProcess("/bin/bash", [speedScript, "slower"])
        refresh()
    }

    @objc func quit() {
        if readerIsRunning() { stopReaderQuietly() }
        NSApplication.shared.terminate(nil)
    }

    @objc func nextParagraph() { move { $0.paragraph += 1 } }

    @objc func restartPage() { move { $0.paragraph = 0 } }

    @objc func nextPage() {
        move {
            $0.page += 1
            $0.paragraph = 0
        }
    }

    @objc func previousPage() {
        move {
            $0.page = max(0, $0.page - 1)
            $0.paragraph = 0
        }
    }

    @objc func previousParagraph() {
        move { bookmark in
            if bookmark.paragraph > 0 {
                bookmark.paragraph -= 1
            } else if bookmark.page > 0 {
                bookmark.page -= 1
                bookmark.paragraph = -1
            }
        }
    }

    // Stops the reader, edits the saved place, then resumes if it was reading.
    func move(_ change: (inout Bookmark) -> Void) {
        let wasRunning = readerIsRunning()
        if wasRunning { stopReaderQuietly() }
        guard var bookmark = latestBookmark() else { return }
        change(&bookmark)
        save(bookmark)
        if wasRunning { runProcess("/bin/bash", [toggleScript]) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.refresh() }
    }
}

@main
enum ReadAloudMenuApp {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = MenuController()
        withExtendedLifetime(controller) { app.run() }
    }
}
