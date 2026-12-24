#!/usr/bin/env python3
"""Update the normalized Mixamo vertex masks in place. No UV, mesh,
texture, or animation bytes change. Input: character/mixamo from b133."""
import json
from pathlib import Path
from struct import unpack_from, pack_into


def region(v, lo, hi, feather):
    return max(0, min(1, (v-lo)/feather, (hi-v)/feather))


def edit(path):
    data = bytearray(path.read_bytes())
    size, = unpack_from('<I', data, 12)
    doc = json.loads(data[20:20+size])
    payload = 28+size
    for mesh in doc['meshes']:
        for prim in mesh['primitives']:
            a = doc['accessors'][prim['attributes']['POSITION']]
            v = doc['bufferViews'][a['bufferView']]
            pos = payload+v.get('byteOffset', 0)+a.get('byteOffset', 0)
            c = doc['accessors'][prim['attributes']['COLOR_0']]
            assert c['componentType'] == 5121 and c['type'] == 'VEC4' and c['count'] == a['count']
            colors = payload+doc['bufferViews'][c['bufferView']].get('byteOffset', 0)+c.get('byteOffset', 0)
            for i in range(a['count']):
                x, y, z = unpack_from('<fff', data, pos+i*v.get('byteStride', 12))
                r, g, b, alpha = unpack_from('<BBBB', data, colors+i*4)
                if path.stem == 'bowler':
                    # The grey forearm and hand are painted on the original
                    # atlas. Mask them spatially while preserving its detail.
                    sleeve = region(abs(x), .108, .236, .030)*region(y,.644,.860,.030)
                    arm = region(abs(x), .205, .520, .023)*region(y,.626,.898,.027)
                    r = max(r, round(255*sleeve))
                    b = round(255*arm)
                else:
                    pad = region(y,.082,.455,.055)*region(z,-.035,.145,.049)
                    alpha = 255-round(255*pad)
                pack_into('<BBBB', data, colors+i*4, r, g, b, alpha)
    path.write_bytes(data)


if __name__ == '__main__':
    directory = Path('character/mixamo')
    for role in ('bowler', 'keeper'):
        edit(directory / (role+'.glb'))
