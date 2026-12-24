#!/usr/bin/env python3
"""Make the game-only sleeve-weight variant of the supplied neutral batter.

Usage: python tools/player_art/make_batter_sleeve.py

The rest mesh, animation, pads, hand and embedded bat are kept byte for byte.
Only local right sleeve JOINTS_0 / WEIGHTS_0 entries are changed. The new
file references the original texture instead of embedding a second copy.
"""
import json
import math
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "character/mixamo/batter-swing-clean.glb"
OUT = ROOT / "character/mixamo/batter-swing-game-sleeve.glb"


def smooth(a, b, x):
    u = max(0.0, min(1.0, (x - a) / (b - a)))
    return u * u * (3.0 - 2.0 * u)


def make():
    data = bytearray(SOURCE.read_bytes())
    length, = struct.unpack_from("<I", data, 12)
    gltf = json.loads(data[20 : 20 + length])
    binary = 28 + length
    skin = gltf["skins"][0]
    nodes = gltf["nodes"]
    joints = {nodes[node]["name"]: i for i, node in enumerate(skin["joints"])}
    arm = joints["mixamorigRightArm"]
    forearm = joints["mixamorigRightForeArm"]
    shoulder = joints["mixamorigRightShoulder"]
    sleeve_bones = {arm, forearm, shoulder, joints["mixamorigSpine2"]}
    attrs = gltf["meshes"][0]["primitives"][0]["attributes"]

    def read_attribute(name, component, size):
        acc = gltf["accessors"][attrs[name]]
        view = gltf["bufferViews"][acc["bufferView"]]
        assert acc["componentType"] == component and view["buffer"] == 0
        assert view.get("byteStride", size) == size
        return binary + view.get("byteOffset", 0) + acc.get("byteOffset", 0), acc["count"]

    xyz, count = read_attribute("POSITION", 5126, 12)
    bone, jcount = read_attribute("JOINTS_0", 5123, 8)
    weight, wcount = read_attribute("WEIGHTS_0", 5126, 16)
    assert count == jcount == wcount
    changed = 0
    for i in range(count):
        x, y, z = struct.unpack_from("<3f", data, xyz + i * 12)
        # Bind coordinates are in the checked-in rig's model space. The
        # outside of the right sleeve is -X, and the elbow pivot is x=-.25.
        # Preserve the body, glove, and the separate embedded bat primitive.
        along = -x + 0.152 * (y - 0.75) - 0.070 * (z + 0.025)
        mix = .887 * smooth(.152, .204, along) * (1.0 - smooth(.265, .283, along))
        if mix == 0.0 or not (0.654 < y < 0.846 and abs(z + .029) < .101):
            continue
        oldj = struct.unpack_from("<4H", data, bone + i * 8)
        oldw = struct.unpack_from("<4f", data, weight + i * 16)
        sleeve = sum(w for j, w in zip(oldj, oldw) if j in sleeve_bones)
        mix *= smooth(.60, .90, sleeve)
        if mix == 0.0:
            continue
        elbow = smooth(.202, .294, along)
        root = .067 * (1.0 - smooth(.162, .241, along))
        result = {}
        for j, w in zip(oldj, oldw):
            result[j] = result.get(j, 0.0) + w * (1.0 - mix)
        result[arm] = result.get(arm, 0.0) + mix * (1.0 - elbow - root)
        result[shoulder] = result.get(shoulder, 0.0) + mix * root
        result[forearm] = result.get(forearm, 0.0) + mix * elbow
        four = sorted(result.items(), key=lambda pair: (-pair[1], pair[0]))[:4]
        four += [(0, 0.0)] * (4 - len(four))
        total = math.fsum(w for _, w in four)
        struct.pack_into("<4H", data, bone + i * 8, *(j for j, _ in four))
        struct.pack_into("<4f", data, weight + i * 16, *(w / total for _, w in four))
        changed += 1
    assert 700 < changed < 3000, changed
    # Original atlas is the last buffer view. Reuse the existing, identical
    # atlas file; rest mesh, inverse binds, animation and bat data stay intact.
    (image,) = gltf["images"]
    assert image["bufferView"] == len(gltf["bufferViews"]) - 1
    atlas = gltf["bufferViews"].pop()
    start = atlas["byteOffset"]
    assert start + atlas["byteLength"] == gltf["buffers"][0]["byteLength"]
    atlas_file = SOURCE.with_name(SOURCE.stem + "_0.png")
    assert atlas_file.read_bytes() == data[binary + start : binary + start + atlas["byteLength"]]
    gltf["images"] = [{"uri": atlas_file.name}]
    gltf["buffers"][0]["byteLength"] = start
    scene = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    scene += b" " * (-len(scene) % 4)
    assert start % 4 == 0
    result = struct.pack("<4sII", b"glTF", 2, 28 + len(scene) + start)
    result += struct.pack("<I4s", len(scene), b"JSON") + scene
    result += struct.pack("<I4s", start, b"BIN\0") + data[binary : binary + start]
    OUT.write_bytes(result)
    print(f"Changed sleeve weights on {changed}/{count} vertices in {OUT.name}")


if __name__ == "__main__":
    make()
