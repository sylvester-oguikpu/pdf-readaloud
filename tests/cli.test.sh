#!/bin/bash
# Tests the pdf-readaloud command against a fresh build. Run from the repo: tests/cli.test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
prefix=$(mktemp -d)
trap 'rm -rf "$prefix"' EXIT
./build.sh "$prefix" >/dev/null 2>&1

failures=0
check() {
  if [[ "$2" == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: expected '$3', got '$2'"; failures=$((failures + 1)); fi
}
cli="$prefix/bin/pdf-readaloud"
check "version matches VERSION" "$("$cli" version)" "$(cat VERSION)"
check "unknown command exits 2" "$("$cli" bogus >/dev/null 2>&1; echo $?)" "2"
check "help exits 0" "$("$cli" --help >/dev/null 2>&1; echo $?)" "0"
check "works through a symlink" "$(ln -s "$cli" "$prefix/link" && "$prefix/link" version)" "$(cat VERSION)"
check "app carries the version" "$(plutil -extract CFBundleShortVersionString raw "$prefix/libexec/PDF Read Aloud.app/Contents/Info.plist")" "$(cat VERSION)"
check "app has its icon" "$([[ -s "$prefix/libexec/PDF Read Aloud.app/Contents/Resources/AppIcon.icns" ]] && echo yes)" "yes"
home="$prefix/home"
settings="$home/Library/Application Support/pdf-readaloud/settings.json"
mkdir -p "$(dirname "$settings")"
echo '{"wordsPerMinute": "fast"}' > "$settings"
check "faster recovers from a text speed" "$(HOME="$home" "$cli" faster 2>/dev/null)" "200"
check "slower stops at 100" "$(echo '{"wordsPerMinute": 100}' > "$settings"; HOME="$home" "$cli" slower)" "100"
exit "$failures"
