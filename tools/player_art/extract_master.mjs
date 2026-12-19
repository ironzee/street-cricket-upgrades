// Extract only the data needed for local detail reprojection. Do not commit dumps.
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { writeFileSync, mkdirSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
const [input, output] = process.argv.slice(2);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
mkdirSync(output, { recursive: true });
for (const file of readdirSync(input).filter(f => /^(sun-chasers|tide-riders)-(male|female)-4k\.glb$/.test(f)).sort()) {
  const root = (await io.read(join(input,file))).getRoot();
  const name = file.slice(0,-4);
  const p = root.listMeshes()[0].listPrimitives()[0];
  const get = key => Array.from(p.getAttribute(key).getArray());
  const mat = p.getMaterial();
  const info = {attrs:{POSITION:get('POSITION'),TEXCOORD_0:get('TEXCOORD_0')},indices:Array.from(p.getIndices().getArray())};
  writeFileSync(join(output,name+'.json'),JSON.stringify(info));
  for (const [i, tex] of [mat.getBaseColorTexture(),mat.getNormalTexture()].entries()) {
    writeFileSync(join(output,`${name}-${i}.jpg`),tex.getImage());
  }
}
