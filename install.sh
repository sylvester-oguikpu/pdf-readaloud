#!/bin/bash
# Installs pdf-readaloud from source: builds into ./build and links ~/.local/bin/pdf-readaloud.
# Rerun after changing the code. For Homebrew, use `brew install sylvester-oguikpu/tap/pdf-readaloud` instead.
set -euo pipefail
cd "$(dirname "$0")"
./build.sh "$PWD/build"
mkdir -p "$HOME/.local/bin"
ln -sfn "$PWD/build/bin/pdf-readaloud" "$HOME/.local/bin/pdf-readaloud"
echo "linked ~/.local/bin/pdf-readaloud"

pid=$(cat "$HOME/Library/Application Support/pdf-readaloud/reader.pid" 2>/dev/null || true)
if [[ -n "$pid" ]] && ps -o args= -p "$pid" 2>/dev/null | grep -q 'pdf-readaloud-reader\.js'; then
  echo "Reading is in progress, so the menu app was not restarted. Run 'pdf-readaloud menu' later."
else
  pkill -x ReadAloudMenu || true
  sleep 1
  "$PWD/build/bin/pdf-readaloud" menu
  echo "menu app started"
fi
echo "Allow Accessibility for PDF Read Aloud when macOS asks, then press ⌃⌥S in Preview to start reading."
