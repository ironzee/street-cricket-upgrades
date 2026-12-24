#!/usr/bin/env python3
"""Normalize stock Godot 4.7 FBX-to-GLB exports without resampling meshes or pixels.
Usage: normalize_mixamo.py <Godot export folder> <runtime folder>
Export each FBX as <role>-export.glb with GLTFDocument.append_from_scene. Keep
source files off the public repo. All dimensions change units, not resolution.
"""
import json
from pathlib import Path
import struct
import sys


def normalize(src, dst, role):
    data = src.read_bytes()
    size, = struct.unpack_from('<I', data, 12)
    doc = json.loads(data[20:20 + size])
    blob = bytearray(data[28 + size:])
    if role != 'flame-bat':
        for node in doc['nodes']:
            if 'translation' in node:
                node['translation'] = [100 * i for i in node['translation']]
            node['name'] = node.get('name', '').replace('mixamorig_', 'mixamorig')
        positions = {p['attributes']['POSITION'] for m in doc['meshes'] for p in m['primitives']}
        def edit(accessor, offsets, scale):
            a = doc['accessors'][accessor]
            v = doc['bufferViews'][a['bufferView']]
            width = {'VEC3': 12, 'MAT4': 64}[a['type']]
            assert a['componentType'] == 5126 and 'sparse' not in a
            start = v.get('byteOffset', 0) + a.get('byteOffset', 0)
            for i in range(a['count']):
                base = start + i * v.get('byteStride', width)
                for channel in offsets:
                    off = base + channel * 4
                    struct.pack_into('<f', blob, off, struct.unpack_from('<f', blob, off)[0] * scale)
            for lim in ['min', 'max']:
                for c in offsets:
                    if lim in a:
                        a[lim][c] *= scale
        for p in positions:
            edit(p, range(3), 100)
        for skin in doc['skins']:
            edit(skin['inverseBindMatrices'], [12, 13, 14], 100)
        for anim in doc.get('animations', []):
            for channel in anim['channels']:
                if channel['target']['path'] != 'translation':
                    continue
                edit(anim['samplers'][channel['sampler']]['output'], range(3), 100)
            anim['name'] = 'source_placeholder'
        # UV and full-resolution textures remain untouched. Vertex colors store
        # kit-region weights only; the shader also requires the cloth hue.
        for mesh in doc['meshes']:
            for p in mesh['primitives']:
                a = doc['accessors'][p['attributes']['POSITION']]
                v = doc['bufferViews'][a['bufferView']]
                start = v.get('byteOffset', 0) + a.get('byteOffset', 0)
                offset = len(blob)
                for i in range(a['count']):
                    x, y, z = struct.unpack_from('<fff', blob, start + i*v.get('byteStride', 12))
                    ax = abs(x)
                    cloth = .505 < y < .825 and ax < .166
                    pants = role == 'bowler' and .095 < y <= .54
                    skin = 0.0
                    if role in ('batter', 'keeper'):
                        sleeve = .171 if role == 'batter' else .185
                        cuff = .353 if role == 'batter' else .361
                        # T-pose mask: the sleeve ends above the elbow, while
                        # the padded glove starts just before the wrist bone.
                        # Keep the full-resolution atlas and all mesh detail.
                        if .670 < y < .828:
                            skin = min(max((ax - sleeve + .016) / .032, 0.0),
                                       max((cuff - ax + .016) / .032, 0.0), 1.0)
                        if role == 'keeper':
                            cloth = (.539 < y < .814 and ax < .158) or (.709 < y < .835 and .096 < ax < sleeve + .005)
                            # The kneepad rises above the knee on the front;
                            # only the thigh cloth and back of the leg tint.
                            pad_top = .387 if z > .005 else .307
                            thigh = max(0.0, min(1.0, (y - pad_top) / .089, (.555 - y) / .033))
                            calf_back = max(0.0, min(1.0, (-z - .060) / .049, (y - .094) / .044))
                            pants = max(thigh, calf_back)
                    # The three channels identify jersey, trousers and bare arms.
                    blob.extend((255 if cloth else 0, round(255 * pants), round(255 * skin), 255))
                doc['bufferViews'].append({'buffer': 0, 'byteOffset': offset,
                                           'byteLength': len(blob)-offset, 'target': 34962})
                p['attributes']['COLOR_0'] = len(doc['accessors'])
                doc['accessors'].append({'bufferView': len(doc['bufferViews'])-1,
                                         'componentType': 5121, 'normalized': True,
                                         'count': a['count'], 'type': 'VEC4'})
    doc['buffers'][0]['byteLength'] = len(blob)
    packed = json.dumps(doc, separators=(',', ':')).encode()
    packed += b' ' * (-len(packed) % 4)
    blob.extend(b'\0' * (-len(blob) % 4))
    dst.write_bytes(struct.pack('<4sIIII', b'glTF', 2, 28 + len(packed) + len(blob),
                                 len(packed), 0x4e4f534a) + packed +
                    struct.pack('<II', len(blob), 0x004e4942) + blob)


if __name__ == '__main__':
    source, output = map(Path, sys.argv[1:3])
    output.mkdir(parents=True, exist_ok=True)
    for model in ('batter', 'bowler', 'keeper', 'flame-bat'):
        normalize(source / f'{model}-export.glb', output / f'{model}.glb', model)
