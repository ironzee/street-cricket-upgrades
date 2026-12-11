#!/usr/bin/env bash
# Run in the repository root after import. Compare full delivery/result logs,
# excluding timestamps and visual-only, build-dependent diagnostic noise.
set -eu
engine="${GODOT:-godot}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for n in 1 2; do
  mkdir -p "$tmp/user$n"
  XDG_DATA_HOME="$tmp/user$n" "$engine" --headless --fixed-fps 60 --path . -- --auto --fast --bowl-first --bowl-auto --quit-at-result --seed=3 --tod=day >"$tmp/full$n" 2>&1
  if grep -q 'SCRIPT ERROR' "$tmp/full$n"; then cat "$tmp/full$n"; exit 1; fi
  grep -E '^\[bowl |^\[ball |^  -> |^\[result\]' "$tmp/full$n" >"$tmp/match$n"
  grep -q '^\[result\]' "$tmp/match$n"
done
diff -u "$tmp/match1" "$tmp/match2"
printf 'Same gameplay trace across two fresh profiles (%s lines)\n' "$(wc -l <"$tmp/match1")"
