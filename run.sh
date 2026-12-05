#!/usr/bin/env bash
# Starts First Breath. Refreshes Godot's class list first (the .godot folder is not in git,
# so after a `git pull` that adds new scripts it can be out of date).
# Usage: ./run.sh [path-to-godot] [extra game arguments...]
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
GODOT="${1:-$HERE/../godot/Godot_v4.3-stable_linux.x86_64}"
[ $# -gt 0 ] && shift
if [ ! -x "$GODOT" ]; then
	echo "Godot not found at: $GODOT"
	echo "Usage: ./run.sh /path/to/Godot_v4.3-stable_linux.x86_64"
	exit 1
fi
"$GODOT" --headless --import --path "$HERE" >/dev/null 2>&1 || true
exec "$GODOT" --path "$HERE" "$@"
