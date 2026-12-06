# Contributing to pdf-readaloud

Thanks for helping. Bug reports, fixes for PDFs that read badly, and small, focused features are all welcome.

## Reporting a bug or asking for a feature

Open an issue and pick a form:

- **Bug report:** something doesn't read, reads the wrong text, or the app misbehaves. The form asks for your
  pdf-readaloud and macOS versions, how you installed it, your system voice and the last log lines
  (`tail -20 ~/Library/Logs/pdf-readaloud.log`). Remove any file paths or book titles you'd rather not share.
- **Feature request:** describe the problem first, then what you'd like to happen.

Please search existing issues first. Don't attach a PDF you don't have the right to share. Describing the
layout (two columns, footnotes, code listings) or quoting a few lines of the page is usually enough to reproduce
a text problem.

For a reading problem, the most useful report quotes what was spoken next to what the page shows, for example:
"reads 'Data Engineering. Lifecycle.' but the heading is one line, 'Data Engineering Lifecycle'".

## Setting up

You need macOS, Preview and the Xcode Command Line Tools (`xcode-select --install`). For the checks you also
need `shellcheck` and Ruby, which validates the issue forms (`brew install shellcheck ruby`). `swift-format` comes
with the Command Line Tools.

```
git clone https://github.com/sylvester-oguikpu/pdf-readaloud.git
cd pdf-readaloud
./install.sh
```

`install.sh` builds into `./build`, links `~/.local/bin/pdf-readaloud` and starts the menu bar app. Rerun it after
each change. A rebuild gives the app a new identity, so macOS asks for Accessibility again; the app prompts for it
itself.

## Making a change

1. For anything beyond a small fix, open an issue first, so we can agree on the approach before you write it.
2. Create a branch from `main`.
3. Keep the change focused: one fix or feature per pull request.
4. Add or update tests for any behaviour you change (see below).
5. Run `./check.sh` and make sure it passes.
6. Update `README.md` if users will notice the change, and add a line under a new "Unreleased" heading in
   `CHANGELOG.md`.
7. Open a pull request and fill in the template.

## The checks

`./check.sh` is the same gate used before every release. It runs:

- `shellcheck` on every shell script
- a YAML check of the issue forms in `.github/ISSUE_TEMPLATE`
- `swift-format lint --strict` on every Swift file, using the repo's `.swift-format` (4-space indent,
  120-character lines). Fix formatting with `xcrun swift-format format -i <file>`.
- a JavaScript syntax check of the reader
- Swift builds with warnings treated as errors
- the tests:

| Test | Covers |
|---|---|
| `tests/text-rules.test.js` | Line joining, hyphens, headings, pauses, links, header and page-number removal, bad settings files |
| `tests/pdf-lines.test.sh` | The PDFKit helper, against a generated PDF with body text, a heading and a footnote |
| `tests/cli.test.sh` | The `pdf-readaloud` command and the build layout |
| `tests/menu.test.sh` | The hotkey parser and the default settings file |

Most reading problems come down to the text rules in `reader/pdf-readaloud-reader.js` (`joinLines`,
`isParagraphBreak`, `stripEdges`, `addPauses`, `replaceLinks`). When fixing one, first add a case to
`tests/text-rules.test.js` that shows the problem, then fix it.

## Code conventions

- Follow the style of the file you're editing. The linters enforce formatting.
- Shell scripts are bash, start with `set -euo pipefail` where practical, and must pass `shellcheck`.
- Don't swallow errors: log them (the menu app and reader write to `~/Library/Logs/pdf-readaloud.log`) or let them
  surface.
- Comments explain why, not what.
- No network access. pdf-readaloud stays fully local.
- The version is kept only in `VERSION`.

## Releasing (maintainer)

1. Move the "Unreleased" changelog entries under the new version, and update `VERSION`.
2. `./check.sh`, then commit.
3. Tag `vX.Y.Z`, push the tag, and create the GitHub Release from the changelog entry.
4. Update the formula in `sylvester-oguikpu/homebrew-tap` (URL and sha256), then run `brew install --build-from-source`,
   `brew test` and `brew audit` before pushing it.

## Licence

By contributing, you agree that your contributions are licensed under the project's [MIT licence](LICENSE).
