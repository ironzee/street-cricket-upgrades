#!/usr/bin/env bash
# Run the gdUnit4 suites headless. Usage: G=/path/to/godot test/run_tests.sh
set -e
cd "$(dirname "$0")/.."
G=${G:-godot}
$G --headless --path . --import --quit >/dev/null 2>&1 || true
$G --headless --path . -s -d res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://test -c
