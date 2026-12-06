# pdf-readaloud

Listen to the PDF open in macOS Preview, starting from the page you are looking at. pdf-readaloud cleans the
text before it is spoken (joined lines, no page numbers, headers or footnotes), reads it in your system voice
(Siri voices included), and turns Preview's pages as it goes. One key (⌃⌥S) starts it and the same key stops it. The
next press carries on where you left off.

## Why it exists

This started with a simple complaint: Siri Voice 1 sounded fluent in most places, but when it read a PDF it
stumbled at the end of every line. Its pitch dropped, it paused, and then it carried on mid-sentence.

The voice was not the problem. A PDF stores text as lines placed on a page, not as sentences. When you select
text in Preview and use Speak Selection, every visual line arrives with a line break after it, and every voice
reads a line break as the end of a phrase. The same text also brings along the clutter of a printed page:
words split with a hyphen across two lines ("infor-" / "mation"), page numbers, the book title repeated at the
top of every page, footnotes, and footnote markers stuck to the ends of words. Switching voices did not help, and
Speak Selection only reads what you have selected.

So pdf-readaloud does the cleanup first, then speaks. Along the way it gained the things you want when listening
to a whole book: start from the current page, follow along in Preview, stop and resume, and adjust the speed.

## Features

- **Starts from Preview's current page.** Open the PDF, go to a page, press your key. Nothing needs selecting.
- **Cleans the text:**
  - joins wrapped lines into sentences
  - rejoins hyphenated words (`-`, `‐` U+2010 and soft hyphens)
  - removes page numbers and running headers and footers (lines repeated at the top or bottom of many pages)
  - drops footnotes and footnote markers (text much smaller than the body text)
  - reads headings as their own sentence (text larger than the body text)
  - reads web addresses as "link"
- **Natural pauses** after commas and sentence ends.
- **Follows along:** turns Preview's page as reading moves on, while Preview is in front. It never takes the
  keyboard from another app, and it catches up when you switch back to Preview.
- **Remembers your place** in each book, and resumes the paragraph that was interrupted.
- **Global hotkey** ⌃⌥S, and **menu bar controls:** start/stop, previous/next paragraph, restart page,
  previous/next page, faster/slower, open at login.
- **Pauses when your screen sleeps.**
- **Fully local.** No network access, no accounts.

## Requirements

- macOS with Preview and the Xcode Command Line Tools (for `swiftc`). Install them with `xcode-select --install`.
- Tested on macOS 27.0.1 only. Earlier versions may work but are untested.

## Install

### With Homebrew

```
brew tap sylvester-oguikpu/tap
brew trust sylvester-oguikpu/tap
brew install pdf-readaloud
```

Recent Homebrew versions only load formulae from taps you have trusted, which is what the second line does.

### From source

```
git clone https://github.com/sylvester-oguikpu/pdf-readaloud.git
cd pdf-readaloud
./install.sh
```

This builds into `./build` and links `~/.local/bin/pdf-readaloud`. Rerun `./install.sh` after changing the code.

## One-time setup

1. Start the menu bar app: `pdf-readaloud menu`. A book icon appears in the menu bar.
2. macOS asks to give **PDF Read Aloud** Accessibility access. Turn it on in **System Settings > Privacy &
   Security > Accessibility**. pdf-readaloud needs it to read Preview's window title (to find your page) and to use
   Preview's Go to Page menu (to turn pages). Until it's on, the menu shows **Allow Accessibility…** and reading
   is disabled.
3. The first time it reads, macOS asks whether **PDF Read Aloud** may control **System Events** and **Preview**.
   Click **Allow** for both.
4. Optional: tick **Open at login** in the menu.

That's all. There's no Shortcuts setup.

**After an upgrade or a rebuild,** macOS asks for Accessibility again. pdf-readaloud is signed on your Mac
rather than with a paid Apple developer certificate, so macOS treats each build as a new app. The app handles
this itself: when it finds it has no permission, it clears its own outdated entry and shows macOS's prompt again,
so you only need to switch it back on.

## Use

1. Open a PDF in Preview and go to the page you want to start from.
2. Press **⌃⌥S** (Control + Option + S). Reading starts at the top of that page.
3. Press it again to stop. Your place is saved.
4. Press it again to resume. If you have moved Preview to a different page since stopping, reading starts from
   that page instead.

The menu bar icon shows a speaker while reading and a book when stopped. Its menu has a status line
(book, page, paragraph), the active hotkey, and these controls:

| Item | Does |
|---|---|
| Start / resume reading, Stop reading | Same as the hotkey |
| Previous paragraph, Next paragraph | Jump one paragraph |
| Restart this page, Previous page, Next page | Jump to the start of a page |
| Faster, Slower | 10 words per minute, applied from the next paragraph |
| Open at login | Start the menu bar app when you log in |
| Open settings file | Opens settings.json in your text editor |
| Stop reading and quit | Stops reading and closes the menu bar app |

From a terminal: `pdf-readaloud faster`, `pdf-readaloud slower`, `pdf-readaloud version`. `pdf-readaloud toggle`
also works, but when run from a terminal it uses the terminal's Accessibility permission, not the app's. The same
applies if you'd rather trigger it from a Shortcuts shortcut: give Shortcuts the permission.

## Configuration

`~/Library/Application Support/pdf-readaloud/settings.json` holds the settings. The menu bar app creates it with
these defaults the first time it starts (it never changes an existing file). Open it with **Open settings file**
in the menu:

```json
{
  "hotkey": "ctrl+opt+S",
  "wordsPerMinute": 190
}
```

- **hotkey:** modifiers `ctrl`, `opt`, `shift`, `cmd` (at least one besides shift) plus one letter or digit,
  joined with `+`. Restart the menu bar app after changing it. If another app already uses the combination,
  the menu says the hotkey is unavailable.
- **wordsPerMinute:** set with Faster and Slower in the menu, or `pdf-readaloud faster|slower`. The range is 100
  to 300, and the default is 190.
- **Voice:** pdf-readaloud speaks in the system voice, so change it in **System Settings > Accessibility >
  Spoken Content > System Voice**. Siri voices can only be used this way.

## How it works

| Part | Role |
|---|---|
| `bin/pdf-readaloud` | The command; dispatches to the files in `libexec` |
| `reader/toggle.sh` | Starts the reader in its own process group, or stops that group |
| `reader/pdf-readaloud-reader.js` | The reader (JavaScript for Automation). Finds Preview's page and document, cleans each page, speaks one paragraph at a time with `say`, saves its place, turns pages |
| `helper/pdf-lines.swift` | Uses PDFKit to list a page's lines tagged as heading or body by font size, dropping footnote-sized text |
| `reader/speed.sh` | Changes the speed setting |
| `menu/ReadAloudMenu.swift`, `menu/Hotkey.swift`, `menu/Settings.swift` | The menu bar app: hotkey, permission check, controls, default settings. It launches the reader, so the reader runs under the app's Accessibility permission |
| `menu/make-icon.swift` | Draws the app icon at build time |

Running the reader in its own process group means stopping it ends its `say` too, without touching speech from
any other app.

## Privacy

Everything runs on your Mac. pdf-readaloud makes no network connections. It reads the PDF you have open in
Preview and writes only these files:

| Path | Contents |
|---|---|
| `~/Library/Application Support/pdf-readaloud/bookmarks.json` | Saved place per book (file path, page, paragraph) |
| `~/Library/Application Support/pdf-readaloud/settings.json` | Speed and hotkey |
| `~/Library/Application Support/pdf-readaloud/speaking.txt` | The paragraph being spoken |
| `~/Library/Application Support/pdf-readaloud/reader.pid` | Process ID while reading |
| `~/Library/Logs/pdf-readaloud.log` | Starts, stops, page turns, pauses and errors |

## Limitations

- Code listings, tables and figure labels are read like any other text.
- Positions are kept per paragraph, not per word: stopping replays the interrupted paragraph from its start.
- Finding your page depends on Preview's window title containing "Page X of Y".
- Page turns only happen while Preview is the app in front, so the reader never types into another app.
- Two-column layouts may be read in the wrong order, depending on how the PDF stores its text.

## Uninstall

1. Stop reading, and quit the menu bar app (Stop reading and quit).
2. `brew uninstall pdf-readaloud`, or for a source install `rm ~/.local/bin/pdf-readaloud` and delete the clone.
3. Optional: remove **PDF Read Aloud** from **System Settings > Privacy & Security > Accessibility**, and delete
   its data with `rm -r ~/Library/Application\ Support/pdf-readaloud ~/Library/Logs/pdf-readaloud.log`.

## Development

```
./check.sh
```

Runs `shellcheck`, `swift-format lint --strict`, a JavaScript syntax check, warnings-as-errors Swift builds and the
tests:
- `tests/text-rules.test.js`: the text cleanup rules
- `tests/pdf-lines.test.sh`: the PDFKit helper against a generated PDF
- `tests/cli.test.sh`: the command and the build layout
- `tests/menu.test.sh`: the hotkey parser and default settings file

Run it before every commit. The version is kept in `VERSION`, and `build.sh` stamps it into the app.

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to report bugs, request features and send changes.

## Licence

MIT. See [LICENSE](LICENSE).
