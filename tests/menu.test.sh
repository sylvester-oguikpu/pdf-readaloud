#!/bin/bash
# Tests the menu app's hotkey parser and settings defaults. Run from the repo: tests/menu.test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -parse-as-library menu/Hotkey.swift menu/Settings.swift tests/MenuTests.swift -o build/menu-tests
build/menu-tests
