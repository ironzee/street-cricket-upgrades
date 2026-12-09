#!/usr/bin/env bash
# Upgrade #191: size check before each deploy. Fails the build over budget.
# Usage: tools/size_check.sh [out_dir]   (default out/)
set -u
OUT="${1:-out}"
PCK_MAX=$((3 * 1024 * 1024))
TOT_MAX=$((45 * 1024 * 1024))
pck=$(stat -c%s "$OUT/index.pck" 2>/dev/null || echo 0)
tot=$(du -sb "$OUT" | cut -f1)
printf 'index.pck: %.2f MB (budget %.0f MB)\n' "$(echo "$pck/1048576" | bc -l)" "$(echo "$PCK_MAX/1048576" | bc -l)"
printf 'total:     %.2f MB (budget %.0f MB)\n' "$(echo "$tot/1048576" | bc -l)" "$(echo "$TOT_MAX/1048576" | bc -l)"
if [ "$pck" -gt "$PCK_MAX" ] || [ "$tot" -gt "$TOT_MAX" ]; then
  echo "SIZE BUDGET FAILED" >&2
  exit 1
fi
echo "size budget OK"
