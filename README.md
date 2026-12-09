# pdf-readaloud

Listen to the PDF open in macOS Preview, starting from the page you're on. pdf-readaloud cleans the text for
speech, reads it in your system voice (Siri voices included) and turns Preview's pages as it goes. Press ⌃⌥S to
start, and again to stop; the next press resumes where you left off.

## Why

Siri Voice 1 stumbled at the end of every line when reading a PDF with Speak Selection. The voice wasn't the
problem: a PDF stores text as visual lines, so every line arrives with a break that voices read as the end of a
phrase, along with split hyphens, page numbers, running headers and footnotes. pdf-readaloud removes all of that
before speaking.

## Features

- Starts from Preview's current page; nothing to select.
- Joins wrapped lines and hyphenated words; drops page numbers, running headers, footnotes and footnote markers;
  skips numbered citations like [11]; reads headings as their own sentence and web addresses as "link".
- Natural pauses after commas and sentence ends.
- Turns Preview's pages while Preview is in front, without ever typing into another app.
- Remembers your place in each book.
- Menu bar controls: paragraph and page jumps, faster/slower, open at login. Pauses when the screen sleeps.
- Fully local: no network access, no accounts.

## Install

Requires macOS with Preview and the Xcode Command Line Tools (`xcode-select --install`). Tested on macOS 27.0.1.

```
brew tap sylvester-oguikpu/tap
brew trust sylvester-oguikpu/tap
brew install pdf-readaloud
```

Or from source: clone this repo and run `./install.sh` (builds into `./build`, links `~/.local/bin/pdf-readaloud`).

## Setup

1. Run `pdf-readaloud menu`. A book icon appears in the menu bar.
2. Allow **PDF Read Aloud** in **System Settings > Privacy & Security > Accessibility** when macOS asks. It needs
   this to find Preview's page and turn it.
3. On first reading, click **Allow** when macOS asks to let it control System Events and Preview.
4. Optional: tick **Open at login** in the menu.

After an upgrade or rebuild, macOS asks for Accessibility again (the app is signed locally, not with an Apple
developer certificate). The app re-prompts by itself; switch it back on.

## Use

Open a PDF in Preview, go to a page and press **⌃⌥S**. Press it again to stop. If you move Preview to another page
while stopped, reading starts from that page instead of your saved place.

The menu bar icon is a speaker while reading and a book when stopped. Its menu has start/stop, previous/next
paragraph, restart page, previous/next page, faster/slower (10 words per minute, from the next paragraph), open at
login, open settings file, and stop reading and quit.

From a terminal: `pdf-readaloud faster`, `slower`, `version`. `pdf-readaloud toggle` also works but uses the
terminal's own Accessibility permission.

## Settings

`~/Library/Application Support/pdf-readaloud/settings.json`, created with defaults on first launch:

```json
{ "hotkey": "ctrl+opt+S", "wordsPerMinute": 190 }
```

- **hotkey:** `ctrl`, `opt`, `shift`, `cmd` (at least one besides shift) plus a letter or digit. Restart the menu
  bar app after changing it.
- **wordsPerMinute:** 100 to 300.
- **Voice:** follows **System Settings > Accessibility > Spoken Content > System Voice**.

## Privacy

Everything stays on your Mac. pdf-readaloud only writes to `~/Library/Application Support/pdf-readaloud/`
(saved places, settings, the paragraph being spoken) and `~/Library/Logs/pdf-readaloud.log`.

## Limitations

- Code listings, tables and figure labels are read like other text.
- Stopping replays the interrupted paragraph from its start.
- Two-column layouts may be read out of order, depending on the PDF.

## Uninstall

Quit the menu bar app (**Stop reading and quit**), then `brew uninstall pdf-readaloud` (or delete the clone and
`~/.local/bin/pdf-readaloud`). Optionally remove it from the Accessibility list and delete its data:
`rm -r ~/Library/Application\ Support/pdf-readaloud ~/Library/Logs/pdf-readaloud.log`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Run `./check.sh` before every commit.

## Licence

MIT. See [LICENSE](LICENSE).
