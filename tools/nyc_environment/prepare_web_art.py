#!/usr/bin/env python3
"""Set NYC web import sizes only inside a disposable project copy."""
from pathlib import Path
import re
import sys

web_root = Path(sys.argv[1]).resolve()
if (web_root / '.git').exists() or not (web_root / 'project.godot').exists():
    raise SystemExit('Use a copy with project.godot and without .git.')
textures = sorted((web_root / 'art/nyc_environment').glob('*_Rooftop-XI-NYC-*-4K.jpg.import'))
if len(textures) != 14:
    raise SystemExit(f'Expected 14 individual NYC atlas imports, found {len(textures)}')
limits = {i: (0 if i in (9, 10) else 2048 if i in (1, 2, 3, 11, 13, 14) else 1024) for i in range(1, 15)}
for path in textures:
    asset = int(path.name.split('-', 1)[0])
    original = path.read_text()
    result, count = re.subn(r'(?m)^process/size_limit=\d+$', f'process/size_limit={limits[asset]}', original)
    if count != 1 or 'compress/mode=4' not in original:
        raise SystemExit(f'Unexpected GPU import settings for {path.name}')
    if original != result:
        path.write_text(result)
print('Browser: 4K tank/penthouse, 2K nearby buildings/parapets/deck, 1K distance and lanterns. Source images untouched.')
