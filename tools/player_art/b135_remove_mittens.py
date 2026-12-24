#!/usr/bin/env python3
"""Remove only distal mitten faces from the normalized batter GLB index list.

The existing UVs, mesh vertices, skin weights, skeleton, texture sizes and
materials are retained. The new glove cuffs cover the cut at each wrist.
"""
import argparse
import json
import struct
from pathlib import Path


def transform(raw: bytes) -> bytes:
    magic, version, _, text_len, json_type = struct.unpack_from('<5I', raw)
    assert magic == 0x46546C67 and version == 2 and json_type == 0x4E4F534A
    model = json.loads(raw[20:20 + text_len])
    binary = bytearray(raw[28 + text_len:])
    primitive = model['meshes'][0]['primitives'][0]

    def read(id_, layout):
        acc = model['accessors'][id_]
        offset = model['bufferViews'][acc['bufferView']].get('byteOffset', 0) + acc.get('byteOffset', 0)
        total = acc['count'] * (2 if layout == '<3H' else struct.calcsize(layout))
        return acc, offset, list(struct.iter_unpack(layout, binary[offset:offset + total]))

    _, _, coords = read(primitive['attributes']['POSITION'], '<3f')
    acc, off, triangles = read(primitive['indices'], '<3H')
    # The scalar accessor counts indices, not triangles.
    triangles = triangles[:acc['count'] // 3]
    kept = [i for tri in triangles if sum(abs(coords[i][0]) for i in tri) < .371 * 3 for i in tri]
    assert 0 < acc['count'] - len(kept) < 4800
    acc.update(count=len(kept), min=[min(kept)], max=[max(kept)])
    struct.pack_into(f'<{len(kept)}H', binary, off, *kept)
    # Zero the now-unused tail without changing any buffer offsets.
    view = model['bufferViews'][acc['bufferView']]
    end = view.get('byteOffset', 0) + view['byteLength']
    cut = off + len(kept) * 2
    binary[cut:end] = bytes(end-cut)
    text = json.dumps(model, separators=(',', ':')).encode('utf-8')
    text += b' ' * (-len(text) % 4)
    return (struct.pack('<5I', magic, version, len(text)+len(binary)+28, len(text), json_type)
            + text + struct.pack('<II', len(binary), 0x004e4942) + binary)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.write_bytes(transform(args.source.read_bytes()))
