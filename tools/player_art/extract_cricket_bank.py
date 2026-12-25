#!/usr/bin/env python3
"""Bake selected cricket clips into pose landmarks, not imported glTF resources."""
import argparse
import base64
import json
import zlib
from pathlib import Path

import numpy as np
from extract_orthodox_anims import Rig, baked_row, read_glb, HZ, SCALE

SHOTS = {
    'cover_drive': 'Cover Drive',
    'defend': 'Forward Defensive',
    'pull': 'Pull Shot',
    'cut': 'Square Cut',
    'sweep': 'Sweep',
}
# Authored slow section around 0.73 s, omitted for attacking shots. Slerp
# directly between its ends in Godot. No source return after 1.10 s ships.
LAST_FRAME = 66
STALL_WINDOW = (41, 49)


def build(src, out):
    data, buf = read_glb(src)
    by_name = {a['name']: a for a in data['animations']}
    rig = Rig(data, buf)
    rest = rig.pose({}, 0)
    result = {'rate': HZ, 'units': SCALE, 'stride': 52, 'clips': {}}
    for key, name in SHOTS.items():
        tracks, sec = rig.make_tracks(by_name[name])
        assert sec >= LAST_FRAME/HZ
        frames = [i for i in range(LAST_FRAME+1)
                  if key == 'defend' or not STALL_WINDOW[0] < i < STALL_WINDOW[1]]
        rows = np.asarray([baked_row(rig.pose(tracks, i/HZ), rest) for i in frames])
        assert rows.shape[1] == result['stride'] and np.isfinite(rows).all()
        packed = np.rint(rows*SCALE)
        assert np.abs(packed).max() <= 32767
        raw = packed.astype('<i2').tobytes()
        result['clips'][key] = {'name':name,'samples':len(rows),
                                 'data':base64.b64encode(zlib.compress(raw, 9)).decode('ascii')}
    out.write_text(json.dumps(result, separators=(',', ':'))+'\n')
    print(len(result['clips']), 'clips;', out.stat().st_size, 'bytes total')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('glb', type=Path)
    cli.add_argument('--out', type=Path, default=Path('character/materials/cricket_motion_bank.json'))
    args = cli.parse_args()
    build(args.glb, args.out)
