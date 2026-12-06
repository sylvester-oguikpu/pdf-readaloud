// Parses hotkey settings such as "ctrl+opt+S" into the key code and modifier flags RegisterEventHotKey takes.
import Carbon.HIToolbox

struct Hotkey: Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let display: String
}

let defaultHotkeyText = "ctrl+opt+S"

private let letterKeyCodes: [Character: Int] = [
    "A": kVK_ANSI_A, "B": kVK_ANSI_B, "C": kVK_ANSI_C, "D": kVK_ANSI_D, "E": kVK_ANSI_E, "F": kVK_ANSI_F,
    "G": kVK_ANSI_G, "H": kVK_ANSI_H, "I": kVK_ANSI_I, "J": kVK_ANSI_J, "K": kVK_ANSI_K, "L": kVK_ANSI_L,
    "M": kVK_ANSI_M, "N": kVK_ANSI_N, "O": kVK_ANSI_O, "P": kVK_ANSI_P, "Q": kVK_ANSI_Q, "R": kVK_ANSI_R,
    "S": kVK_ANSI_S, "T": kVK_ANSI_T, "U": kVK_ANSI_U, "V": kVK_ANSI_V, "W": kVK_ANSI_W, "X": kVK_ANSI_X,
    "Y": kVK_ANSI_Y, "Z": kVK_ANSI_Z, "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3,
    "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9,
]

// Display order follows macOS menus: ⌃ ⌥ ⇧ ⌘.
private let modifierTable: [(names: Set<String>, flag: Int, symbol: String)] = [
    (["ctrl", "control"], controlKey, "⌃"),
    (["opt", "option", "alt"], optionKey, "⌥"),
    (["shift"], shiftKey, "⇧"),
    (["cmd", "command"], cmdKey, "⌘"),
]

/// Returns nil for anything that isn't modifiers plus one letter or digit, and for shift-only combinations,
/// which would capture ordinary typing.
func parseHotkey(_ text: String) -> Hotkey? {
    let parts = text.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
    guard parts.count >= 2, let keyPart = parts.last, keyPart.count == 1,
        let key = keyPart.uppercased().first, let keyCode = letterKeyCodes[key]
    else { return nil }

    var modifiers = 0
    for part in parts.dropLast() {
        guard let entry = modifierTable.first(where: { $0.names.contains(part.lowercased()) }) else { return nil }
        modifiers |= entry.flag
    }
    guard modifiers & ~shiftKey != 0 else { return nil }

    let symbols = modifierTable.filter { modifiers & $0.flag != 0 }.map(\.symbol).joined()
    return Hotkey(keyCode: UInt32(keyCode), modifiers: UInt32(modifiers), display: symbols + String(key))
}
