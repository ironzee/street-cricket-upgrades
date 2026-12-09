#!/usr/bin/env bash
# Upgrade #190: run gltfpack (meshoptimizer) on every glTF before Godot import.
# Install: npm i -g gltfpack   (or grab the binary from the meshoptimizer releases)
# Usage:   tools/gltfpack.sh            # packs character/*.glb in place
set -eu
if ! command -v gltfpack >/dev/null 2>&1; then
  echo "gltfpack not installed. Install with: npm i -g gltfpack" >&2
  exit 2
fi
for f in character/*.glb art/*.glb; do
  [ -e "$f" ] || continue
  gltfpack -i "$f" -o "$f" -cc -kn
  echo "packed $f"
done
echo "remember: re-run the engine import after packing, and test the web build reads it (upgrade #144)"
