# Changelog

## Unreleased

- Numbered citations such as [11], [3, 7] or [4-6] are no longer read aloud.

## 1.0.0 (2026-12-06)

First public release.

- Reads the PDF open in Preview aloud, starting from the page on screen, with no text selection needed.
- Cleans the text before speaking: joins wrapped lines and hyphenated words (including U+2010 and soft hyphens),
  removes page numbers, running headers and footers, footnotes and footnote markers, and reads web addresses as "link".
- Reads headings as their own sentence, using font size to find them.
- Pauses after commas and sentence ends.
- Turns Preview's page as it reads while Preview is in front, and catches up when you switch back to Preview.
- Saves its place per book, and resumes the interrupted paragraph.
- Menu bar app: status, start/stop, previous/next paragraph, restart page, previous/next page, faster/slower,
  open at login.
- Global hotkey ⌃⌥S to start and stop, changeable in settings.json. No Shortcuts setup needed.
- Asks for Accessibility permission itself, including after an upgrade (it clears its own outdated entry so
  macOS prompts again), and shows what is missing until it is granted.
- Pauses when the screen goes to sleep.
- `pdf-readaloud` command: `toggle`, `faster`, `slower`, `menu`, `version`.
- Uses the system voice, including Siri voices.
- App icon, drawn by `menu/make-icon.swift` at build time.
