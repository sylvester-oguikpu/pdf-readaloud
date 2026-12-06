#!/bin/bash
# Lint, syntax checks and tests. Run before every commit.
set -euo pipefail
cd "$(dirname "$0")"
shellcheck reader/*.sh bin/pdf-readaloud ./*.sh tests/*.sh
ruby -ryaml -e 'ARGV.each { |f| YAML.safe_load_file(f) }' .github/ISSUE_TEMPLATE/*.yml
xcrun swift-format lint --strict menu/*.swift helper/pdf-lines.swift tests/*.swift
mkdir -p build
osacompile -l JavaScript -o build/syntax-check.scpt reader/pdf-readaloud-reader.js
swiftc -O -warnings-as-errors -parse-as-library menu/Hotkey.swift menu/Settings.swift menu/ReadAloudMenu.swift -o build/ReadAloudMenu
swiftc -O -warnings-as-errors helper/pdf-lines.swift -o build/pdf-lines
osascript -l JavaScript tests/text-rules.test.js "$PWD/tests/text-rules.test.js" 2>&1 | grep -v 'ignoring unreadable' | tail -1
tests/pdf-lines.test.sh | tail -1
tests/cli.test.sh | tail -1
tests/menu.test.sh | tail -1
echo "all checks passed"
