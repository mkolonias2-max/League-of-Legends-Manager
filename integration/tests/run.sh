#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
game="$(cd "${1:?Pass the League Manager Godot project directory}" && pwd)"
export MATCH_TEST_DIR="$(mktemp -d)"
export XDG_DATA_HOME="$MATCH_TEST_DIR/user"
echo "Sample directory $MATCH_TEST_DIR"
godot --headless --path "$game" --script "$here/check_handoff.gd"
python3 "$here/validate.py" "$MATCH_TEST_DIR"
