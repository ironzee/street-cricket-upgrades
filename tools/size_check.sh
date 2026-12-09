#!/usr/bin/env bash
# Upgrade #191: size check before each deploy. Fails the build over budget.
# Usage: tools/size_check.sh [out_dir]   (default out/)
set -u
OUT="${1:-out}"
PCK_MAX=$((3 * 1024 * 1024))
TOT_MAX=$((45 * 1024 * 1024))
pck=$(stat -c%s "$OUT/index.pck" 2>/dev/null || echo 0)
tot=$(du -sb "$OUT" | cut -f1)
awk -v p="$pck" -v t="$tot" -v pm="$PCK_MAX" -v tm="$TOT_MAX" 'BEGIN{
  printf "index.pck: %.2f MB (budget %.0f MB)\n", p/1048576, pm/1048576
  printf "total:     %.2f MB (budget %.0f MB)\n", t/1048576, tm/1048576
}'
if [ "$pck" -gt "$PCK_MAX" ] || [ "$tot" -gt "$TOT_MAX" ]; then
  echo "SIZE BUDGET FAILED" >&2
  exit 1
fi
echo "size budget OK"
