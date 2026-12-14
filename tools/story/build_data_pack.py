#!/usr/bin/env python3
"""Generate the release Story bundle from unchanged authored JSON."""
import argparse
import gzip
import io
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / "story/data_pack.bin.gz"


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", type=Path, default=PACK)
    args = cli.parse_args()
    story = ROOT / "story"
    paths = [story / "manifest.json", *story.glob("levels/**/*.json"), *story.glob("exhibitions/**/*.json")]
    data = {f"res://{p.relative_to(ROOT).as_posix()}": json.loads(p.read_bytes()) for p in sorted(paths)}
    serialized = json.dumps(data, ensure_ascii=False, separators=(",", ":"), allow_nan=False).encode("utf-8")
    compressed = io.BytesIO()
    with gzip.GzipFile(filename="", fileobj=compressed, mode="wb", compresslevel=9, mtime=0) as out:
        out.write(serialized)
    packed = compressed.getvalue()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    pending = args.output.with_name(args.output.name + ".pending")
    pending.write_bytes(packed)
    pending.replace(args.output)
    print(f"Story pack: {len(data)} JSON entries, {len(serialized)} decoded bytes, {len(packed)} gzip bytes")


if __name__ == "__main__":
    main()
