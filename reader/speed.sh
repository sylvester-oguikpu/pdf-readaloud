#!/bin/bash
# Changes pdf-readaloud's speed by 10 words per minute: speed.sh faster|slower
# The reader picks the new speed up at its next paragraph. This script owns the 100-300 limits.
set -u
SETTINGS="$HOME/Library/Application Support/pdf-readaloud/settings.json"
mkdir -p "$(dirname "$SETTINGS")"

case "${1:-}" in
  faster) step=10 ;;
  slower) step=-10 ;;
  *) echo "usage: $(basename "$0") faster|slower" >&2; exit 2 ;;
esac

/usr/bin/python3 -I - "$SETTINGS" "$step" <<'PY'
import json, sys
path, step = sys.argv[1], int(sys.argv[2])
try:
    with open(path) as f:
        settings = json.load(f)
except FileNotFoundError:
    settings = {}
except json.JSONDecodeError as error:
    print(f"replacing unreadable {path}: {error}", file=sys.stderr)
    settings = {}
current = settings.get("wordsPerMinute", 190)  # matches DEFAULT_WORDS_PER_MINUTE in pdf-readaloud-reader.js
if not isinstance(current, int) or isinstance(current, bool):
    print(f"ignoring invalid wordsPerMinute {current!r}; starting from 190", file=sys.stderr)
    current = 190
settings["wordsPerMinute"] = max(100, min(300, current + step))
with open(path, "w") as f:
    json.dump(settings, f, indent=2)
print(settings["wordsPerMinute"])
PY
