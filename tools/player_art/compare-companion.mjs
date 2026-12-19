import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';

await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder': MeshoptDecoder});
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const verify = (root) => {
  const list = root.listAccessors();
  const ix = a => list.indexOf(a);
  return {
    arrays: list.map(a => {
      const bytes = a.getArray();
      return [a.getType(), a.getNormalized(), a.getComponentType(), sha(Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength))];
    }),
    textures: root.listTextures().map(a => [a.getMimeType(), sha(a.getImage())]),
    nodes: root.listNodes().map(n => [n.getName(), n.getMatrix(), n.listChildren().map(o => o.getName())]),
    skin: root.listSkins().map(s => [s.listJoints().map(n => n.getName()), ix(s.getInverseBindMatrices())]),
    meshes: root.listMeshes().map(m => [m.getName(), m.listPrimitives().map(p => [ix(p.getIndices()), p.listSemantics().map(s => [s, ix(p.getAttribute(s))]), p.getMaterial()?.getName()])]),
    clips: root.listAnimations().map(a => [a.getName(), a.listChannels().map(c => [c.getTargetNode().getName(), c.getTargetPath(), c.getSampler().getInterpolation(), ix(c.getSampler().getInput()), ix(c.getSampler().getOutput())])]),
  };
};
const original = process.argv[2], input = process.argv[3];
for (const name of readdirSync(input).filter(x => x.endsWith('.glb')).sort()) {
  const a = `${original}/${name}`, b = `${input}/${name}`;
  const x = JSON.stringify(verify((await io.read(a)).getRoot())), y = JSON.stringify(verify((await io.read(b)).getRoot()));
  if (x !== y) throw new Error(`Not equivalent after decoding: ${name}`);
  console.log([name, sha(readFileSync(a)), sha(readFileSync(b)), sha(x)].join('\t'));
}
