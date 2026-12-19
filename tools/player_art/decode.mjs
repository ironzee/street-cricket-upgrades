import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import { writeFileSync } from 'node:fs';
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const dir=process.argv[2];
for (const kind of ['male','female','heads','hair','bat','pads','helmet','keeping-gloves','batting-gloves','2027-player-cap','umpire-hat','cricket-boots']) {
 const doc=await io.read(`${dir}/player-${kind}.glb`);
 const root=doc.getRoot(), nodes={};
 function acc(a) {let v=[], a0=[]; for(let i=0;i<a.getCount();i++) v.push(...a.getElement(i,a0)); return v;}
 for(const n of root.listNodes()) {
   nodes[n.getName()]={matrix:n.getWorldMatrix()};
   if (n.getMesh()) {
    const skin=n.getSkin();
    if(skin) {const arr=acc(skin.getInverseBindMatrices()); const q=skin.listJoints()[0].getWorldMatrix(); nodes[n.getName()].bind=[q,arr.slice(0,16)];}
    nodes[n.getName()].joints=skin?.listJoints().map(j=>j.getName());
    nodes[n.getName()].surfaces=n.getMesh().listPrimitives().map(p=>({
       attrs:Object.fromEntries(p.listSemantics().map(s=>[s,acc(p.getAttribute(s))])),indices:acc(p.getIndices()),
       color:p.getMaterial()?.getBaseColorFactor()??[1,1,1,1], mat:p.getMaterial()?.getName()??'',
       texture: root.listTextures().indexOf(p.getMaterial()?.getBaseColorTexture())
    }));
   }
 }
 for(const [i,tex] of root.listTextures().entries()) { if(tex.getImage()) writeFileSync(`texture-${kind}-${i}.webp`,tex.getImage()); }
 writeFileSync(`decoded-${kind}.json`,JSON.stringify(nodes));
}
