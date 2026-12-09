#!/bin/bash
# #40: overnight bot playtests - play N headless matches and aggregate balance stats.
# Usage: bash tools/bot_playtest.sh [matches] [outdir]
set -u
N=${1:-50}
OUT=${2:-/tmp/bot_playtest}
GODOT_BIN="${GODOT_BIN:-$HOME/godot/godot}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$OUT"
wins=0; losses=0; ties=0; unfinished=0; total_you=0; total_ai=0; max_you=0
for i in $(seq 1 "$N"); do
	timeout 150 "$GODOT_BIN" --headless --path "$REPO" --quit-after 40000 -- --auto --fast --quit-at-result --seed=$i > "$OUT/match_$i.log" 2>&1
	line=$(grep -o '\[result\] [A-Z]* you=[0-9]*/[0-9]* ai=[0-9]*/[0-9]*' "$OUT/match_$i.log" | head -1)
	if [ -z "$line" ]; then unfinished=$((unfinished+1)); continue; fi
	res=$(echo "$line" | awk '{print $2}')
	you=$(echo "$line" | sed 's/.*you=\([0-9]*\).*/\1/')
	ai=$(echo "$line" | sed 's/.*ai=\([0-9]*\).*/\1/')
	case "$res" in
		WIN) wins=$((wins+1));;
		LOSS) losses=$((losses+1));;
		*) ties=$((ties+1));;
	esac
	total_you=$((total_you+you)); total_ai=$((total_ai+ai))
	[ "$you" -gt "$max_you" ] && max_you=$you
done
done_n=$((wins+losses+ties))
{
	echo "bot playtest: $N matches (seeds 1..$N)"
	echo "finished: $done_n   unfinished: $unfinished"
	echo "bot wins: $wins   losses: $losses   ties: $ties"
	[ "$done_n" -gt 0 ] && echo "avg runs: you $((total_you/done_n))   ai $((total_ai/done_n))   best innings $max_you"
} | tee "$OUT/summary.txt"
