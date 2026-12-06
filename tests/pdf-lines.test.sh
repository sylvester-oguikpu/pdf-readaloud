#!/bin/bash
# Tests the pdf-lines helper against a generated PDF. Run from the repo: tests/pdf-lines.test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -O helper/pdf-lines.swift -o build/pdf-lines
swift tests/make-fixture.swift build/fixture.pdf

failures=0
check() {
  if [[ "$2" == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: expected '$3', got '$2'"; failures=$((failures + 1)); fi
}

body=$(build/pdf-lines body build/fixture.pdf 2>/dev/null)
page=$(build/pdf-lines page build/fixture.pdf 0 "$body" 2>/dev/null)
check "body size is 10.5" "$body" "10.5"
check "heading is tagged H" "$(grep -c $'^H\tHeading Number 1$' <<< "$page")" "1"
check "body lines are tagged T" "$(grep -c $'^T\t' <<< "$page")" "4"
check "footnote is dropped" "$(grep -c 'Footnote' <<< "$page" || true)" "0"
check "missing arguments fail" "$(build/pdf-lines page build/fixture.pdf >/dev/null 2>&1; echo $?)" "1"
exit "$failures"
