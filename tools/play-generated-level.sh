#!/usr/bin/env bash
# Linux developer preview; both the copied project and game data are disposable.
set -euo pipefail
if [[ $# != 1 || ! -r $1 ]]; then
  echo 'Использование: GODOT=/path/to/Godot tools/play-generated-level.sh /path/to/level.json' >&2
  exit 2
fi
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
level=$(realpath -- "$1")
godot=$(realpath -- "$(command -v "${GODOT:-godot}")")
tmp=$(mktemp -d "${TMPDIR:-/tmp}/avtovokzal-preview.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
game_pid=
trap '[[ -z $game_pid ]] || kill -TERM "$game_pid" 2>/dev/null || true; exit 130' INT TERM
mkdir -p "$tmp/project" "$tmp/data" "$tmp/config" "$tmp/cache"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
tar --exclude='./.godot' -C "$root/game" -cf - . | tar -C "$tmp/project" -xf -
if ! "$godot" --headless --path "$tmp/project" --import > "$tmp/import.log" 2>&1; then
  cat "$tmp/import.log" >&2
  exit 1
fi
"$godot" --headless --path "$tmp/project" --script "$root/tools/check-levels.gd" -- --solve "$level"
cp -- "$level" "$tmp/project/levels/01-first-dispatch.json"
"$godot" --path "$tmp/project" --resolution 360x800 &
game_pid=$!
wait "$game_pid"
