#!/usr/bin/env python3
"""Bake two retargeted motion tables from the supplied GLB without importing assets.

Usage: python tools/player_art/extract_orthodox_anims.py /path/to/Orthodox-Batsman-v2.glb
Requires numpy and scipy for the offline bake only. The game's rig and bat are untouched.
"""
import argparse
import base64
import json
import struct
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

NAMES = ('Batting Stance - Orthodox v2', 'Straight Drive - Front Foot v2')
HZ = 60
SCALE = 8192
# Keep lead/back directions and anatomical left/right, with source chest +Z
# mapped to the current rig's off-side address. This is a coordinate conversion
# of sampled joints, not a negative scale on the in-game skeleton or mesh.
AXES = np.array(((0, 0, -1), (0, 1, 0), (-1, 0, 0)))
BODY_AXES = np.diag((-1, 1, 1))
KEYS = ('hips','spine','chest','head','foot.L','foot.R','shin.L','shin.R',
        'upper_arm.L','upper_arm.R','forearm.L','forearm.R','bat_prop','grip_top')


def read_glb(path):
    raw = path.read_bytes()
    magic, ver, size, n, json_tag = struct.unpack_from('<4sIIII', raw)
    if (magic, ver, len(raw), json_tag) != (b'glTF', 2, size, 0x4E4F534A):
        raise ValueError('Expected one intact glTF 2.0 binary file')
    data = json.loads(raw[20:20+n])
    size, tag = struct.unpack_from('<II', raw, 20+n)
    if tag != 0x004E4942 or size+28+n != len(raw):
        raise ValueError('Expected an embedded animation buffer')
    return data, memoryview(raw)[28+n:]


def read_accessor(data, buf, i):
    acc = data['accessors'][i]
    view = data['bufferViews'][acc['bufferView']]
    if acc['componentType'] != 5126 or acc.get('sparse') or view['buffer'] != 0:
        raise ValueError('Unexpected animation accessor')
    off = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
    d = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[acc['type']]
    return np.ndarray((acc['count'], d), dtype='<f4', buffer=buf, offset=off,
                      strides=(view.get('byteStride', d*4), 4)).astype(float)


class Rig:
    def __init__(self, data, buf):
        self.data, self.buf = data, buf
        self.nodes = data['nodes']
        lookup = {node.get('name'): i for i, node in enumerate(self.nodes)}
        self.ids = {k: lookup[k] for k in KEYS}
        self.parents = {c: i for i, node in enumerate(self.nodes) for c in node.get('children', [])}
        self.required = set(self.ids.values())
        for i in self.ids.values():
            while i in self.parents:
                i = self.parents[i]
                self.required.add(i)

    def make_tracks(self, anim):
        tracks = {}
        duration = 0
        for c in anim['channels']:
            target = c['target']
            s = anim['samplers'][c['sampler']]
            k, channel = target['node'], target['path']
            if k not in self.required:
                continue
            mode = s.get('interpolation', 'LINEAR')
            if mode not in ('STEP', 'LINEAR') or channel not in ('rotation', 'translation', 'scale'):
                raise ValueError('Unexpected interpolation or track type')
            ts = read_accessor(self.data, self.buf, s['input']).ravel()
            xs = read_accessor(self.data, self.buf, s['output'])
            duration = max(duration, ts[-1])
            interp = Slerp(ts, Rotation.from_quat(xs)) if channel == 'rotation' and mode == 'LINEAR' else None
            tracks.setdefault(k, {})[channel] = (ts, xs, mode, interp)
        return tracks, duration

    def pose(self, tracks, t):
        built = {}

        def visit(i):
            if i in built:
                return built[i]
            node, channels = self.nodes[i], tracks.get(i, {})

            def sample(key, default):
                if key not in channels:
                    return node.get(key, default)
                ts, xs, mode, interp = channels[key]
                if mode == 'STEP':
                    return xs[max(0, min(len(ts)-1, np.searchsorted(ts, t+1e-6, side='right')-1))]
                if interp:
                    return interp(np.clip(t, ts[0], ts[-1])).as_quat()
                return [np.interp(t, ts, a) for a in xs.T]

            local = np.eye(4)
            local[:3, :3] = Rotation.from_quat(sample('rotation', (0, 0, 0, 1))).as_matrix() * sample('scale', (1, 1, 1))
            local[:3, 3] = sample('translation', (0, 0, 0))
            built[i] = visit(self.parents[i]) @ local if i in self.parents else local
            return built[i]

        return {k: visit(i) for k, i in self.ids.items()}


def baked_row(pose, rest):
    def pos(k):
        return AXES @ pose[k][:3, 3]

    def body(k):
        return Rotation.from_matrix(AXES @ pose[k][:3, :3] @ BODY_AXES).as_quat()

    def foot(k):
        delta = pose[k][:3, :3] @ np.linalg.inv(rest[k][:3, :3])
        return Rotation.from_matrix(AXES @ delta @ AXES.T).as_quat()

    def elbow(side):
        # Retarget as a direction from the humeral head rather than a world
        # target. It can then retain the current batter's own upper-arm length.
        d = pos('forearm.' + side) - pos('upper_arm.' + side)
        return d / np.linalg.norm(d)

    return np.concatenate((pos('hips'),body('hips'),body('spine'),body('chest'),body('head'),
                           pos('foot.L'),pos('foot.R'),foot('foot.L'),foot('foot.R'),
                           pos('shin.L'),pos('shin.R'),elbow('L'),elbow('R'),
                           pos('grip_top'),body('bat_prop')))


def build(src, out):
    data, buf = read_glb(src)
    rig = Rig(data, buf)
    by_name = {a['name']: a for a in data['animations']}
    rest = rig.pose({}, 0)
    result = {'rate': HZ, 'units': SCALE, 'stride': 52}
    for key, name in zip(('stance', 'drive'), NAMES):
        tracks, sec = rig.make_tracks(by_name[name])
        rows = np.asarray([baked_row(rig.pose(tracks, i/HZ), rest) for i in range(round(sec*HZ)+1)])
        assert rows.shape[1] == result['stride'] and np.isfinite(rows).all()
        packed = np.rint(rows*SCALE)
        assert np.abs(packed).max() <= 32767
        result[key] = {'name': name, 'samples': len(rows), 'data': base64.b64encode(packed.astype('<i2').tobytes()).decode('ascii')}
    out.write_text(json.dumps(result, separators=(',', ':'))+'\n')
    print(out, out.stat().st_size, 'bytes; animation samples only')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('glb', type=Path)
    cli.add_argument('--out', type=Path, default=Path('character/materials/orthodox_v2_motion.json'))
    args = cli.parse_args()
    build(args.glb, args.out)
