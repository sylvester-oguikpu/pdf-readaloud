#!/bin/bash
# Starts pdf-readaloud's reader, or stops it if it is already running.
set -u
LOG="$HOME/Library/Logs/pdf-readaloud.log"
SUPPORT_DIR="$HOME/Library/Application Support/pdf-readaloud"
PID_FILE="$SUPPORT_DIR/reader.pid"
READER="$(dirname "$(readlink -f "$0")")/pdf-readaloud-reader.js"
mkdir -p "$SUPPORT_DIR"

reader_pid=$(cat "$PID_FILE" 2>/dev/null)
# The PID is checked against the process's command so a reused PID is never killed.
if [[ -n "$reader_pid" ]] && ps -o args= -p "$reader_pid" 2>/dev/null | grep -q 'pdf-readaloud-reader\.js'; then
  # The reader leads its own process group, so this ends it, its shell and its `say`, and nothing else.
  kill -TERM -- "-$reader_pid"
  rm -f "$PID_FILE"
  echo "$(date '+%F %T') stopped" >> "$LOG"
else
  echo "$(date '+%F %T') starting" >> "$LOG"
  # A new session keeps the reader alive if whatever started it (the menu app, a terminal) quits, and gives it its
  # own process group for the stop above.
  # PDFKit's repeated "CoreGraphics PDF has logged an error" line is dropped so real errors stand out.
  # shellcheck disable=SC2016  # $1 and $2 belong to the inner bash, not this one.
  /usr/bin/python3 -I -c '
import subprocess, sys
reader = subprocess.Popen(
    ["/bin/bash", "-c", "exec osascript -l JavaScript \"$1\" 2> >(grep --line-buffered -v \"CoreGraphics PDF has logged an error\" >> \"$2\") >> \"$2\"", "reader", sys.argv[2], sys.argv[1]],
    start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
print(reader.pid)' "$LOG" "$READER" > "$PID_FILE"
fi
