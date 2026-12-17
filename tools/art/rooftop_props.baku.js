// Baku 0.7.2 / Psychoscript. Run in an empty Blender session.
// Mesh axes below are Godot's (Y up); export through Blender's glTF exporter.
const groups = new Map();
const palette = {
  petrol:[0.027,0.23,0.27], teal:[0.034,0.37,0.39], deep:[0.023,0.10,0.13],
  rust:[0.54,0.17,0.084], sienna:[0.29,0.08,0.04], iron:[0.11,0.067,0.07],
  gold:[0.94,0.53,0.14], cream:[0.91,0.80,0.56], coral:[0.74,0.24,0.12],
};
function poly(asset,key,points) {
  const id = `${asset}_${key}`;
  if (!groups.has(id)) groups.set(id,{key,v:[],f:[]});
  const g=groups.get(id), n=g.v.length;
  for(const [x,y,z] of points) g.v.push([x,-z,y]);
  g.f.push(points.map((_,i)=>n+i));
}
function box(asset,key,x,y,z,w,h,d,tilt=0) {
  const vv=[[-1,-1,-1],[1,-1,-1],[1,1,-1],[-1,1,-1],[-1,-1,1],[1,-1,1],[1,1,1],[-1,1,1]].map(([a,b,c])=>{
    const u=a*w/2,v=b*h/2;
    return [x+u*Math.cos(tilt)-v*Math.sin(tilt),y+u*Math.sin(tilt)+v*Math.cos(tilt),z+c*d/2];
  });
  for(const f of [[3,2,1,0],[4,5,6,7],[0,4,7,3],[1,2,6,5],[0,1,5,4],[3,7,6,2]]) poly(asset,key,f.map(i=>vv[i]));
}
function rings(asset,key,x,z,profile,n=16) {
  const rs=profile.map(([y,r])=>Array.from({length:n},(_,i)=>[x+r*Math.cos(i*2*Math.PI/n),y,z+r*Math.sin(i*2*Math.PI/n)]));
  for(let p=0;p<rs.length-1;p++) for(let i=0;i<n;i++) {
    const j=(i+1)%n; poly(asset,key,[rs[p][i],rs[p+1][i],rs[p+1][j],rs[p][j]]);
  }
  poly(asset,key,rs[0]); poly(asset,key,rs[rs.length-1].slice().reverse());
}
const tank=(id,body,rib,accent) => {
  for (const x of [-1.34,1.34]) for (const z of [-1.34,1.34]) {
    box(id,'iron',x,1.59,z,.18,3.18,.18); box(id,'cream',x,.09,z,.36,.18,.36);
  }
  for (const z of [-1.34,1.34]) {
    box(id,'iron',0,1.65,z,.15,3.87,.14,.75);
    box(id,'iron',0,1.65,z,.15,3.87,.14,-.75);
  }
  box(id,'iron',0,3.06,0,3.30,.21,3.30);
  rings(id,body,0,0,[[3.13,1.69],[3.40,2.07],[5.66,2.07],[6.02,1.75],[6.11,.83]]);
  for (const y of [3.53,4.24,5.04,5.64]) rings(id,rib,0,0,[[y-.055,2.061],[y-.035,2.14],[y+.035,2.14],[y+.055,2.061]]);
  rings(id,'iron',0,0,[[6.1,.62],[6.23,.62],[6.32,.53]],12);
  box(id,accent,0,6.34,0,.32,.11,.12);
  for (const x of [.83,1.31]) box(id,'gold',x,1.71,1.80,.085,3.42,.085);
  for(let i=0;i<7;i++) box(id,'gold',1.07,.37+i*.43,1.80,.49,.075,.075);
  // Outlet pipe is separate from the support silhouette.
  rings(id,'iron',-1.18,1.54,[[2.20,.09],[3.52,.09]],8);
  box(id,'gold',-1.18,2.64,1.63,.27,.07,.28,.35);
};
tank('TankTeal','petrol','teal','gold');
tank('TankRust','rust','sienna','coral');
const id='Mural';
function face(key,z,points) { poly(id,key,points.map(([x,y])=>[x,y,z])); }
function rect(key,z,l,b,r,t) {face(key,z,[[l,b],[r,b],[r,t],[l,t]]);}
function mark(key,z,x,y,len,w,a) {
  const c=Math.cos(a),s=Math.sin(a);
  face(key,z,[[-len/2,-w/2],[len/2,-w/2],[len/2,w/2],[-len/2,w/2]].map(([u,v])=>[x+c*u-s*v,y+s*u+c*v]));
}
rect('cream',.031,-3.30,-1.90,3.30,1.90);
rect('deep',.037,-3.18,-1.78,3.18,1.78);
rect('teal',.041,-3.08,-1.68,3.08,1.68);
const sun=[-1.62,.48];
face('gold',.054,Array.from({length:20},(_,i)=>[sun[0]+.71*Math.cos(i*Math.PI/10),sun[1]+.71*Math.sin(i*Math.PI/10)]));
for(let i=0;i<7;i++) {const a=i*Math.PI/6; mark('cream',.055,sun[0]+.94*Math.cos(a),sun[1]+.94*Math.sin(a),.22,.045,a);}
// Stepped neighborhood silhouette across the bottom of the painted panel.
face('deep',.058,[[-3.08,-1.68],[3.08,-1.68],[3.08,-.99],[2.53,-.99],[2.53,-1.24],[1.72,-1.24],[1.72,-.97],[.93,-.97],[.93,-1.25],[.41,-1.25],[.41,-.84],[-.33,-.84],[-.33,-1.10],[-.87,-1.10],[-.87,-.53],[-1.34,-.53],[-1.34,-.97],[-1.89,-.97],[-1.89,-.68],[-2.52,-.68],[-2.52,-.89],[-3.08,-.89]]);
for (const x of [-2.81,-2.38,-2.15,-1.63,-1.15,-.13,.16,1.13,1.42,2.74]) rect('gold',.062,x,-1.43,x+.09,-1.31);
// Large XI with offset shadow, legible from the batter camera.
for(const [key,z,dx,dy] of [['deep',.065,.095,-.09],['cream',.071,0,0]]) {
  mark(key,z,.71+dx,.39+dy,1.93,.27,1.04);
  mark(key,z,.71+dx,.39+dy,1.93,.27,-1.04);
  rect(key,z,1.67+dx,-.43+dy,1.99+dx,1.21+dy);
  rect(key,z,1.49+dx,.96+dy,2.17+dx,1.21+dy);
  rect(key,z,1.49+dx,-.43+dy,2.17+dx,-.18+dy);
}
mark('coral',.072,2.64,1.13,.41,.17,.20);
for(const [name,g] of groups) {
  const mesh=D.meshes.new(name); mesh.from_pydata(g.v,[],g.f); mesh.update();
  let m=D.materials.get(g.key);
  if (!m) {
    m=D.materials.new(g.key); m.diffuse_color=[...palette[g.key],1]; m.use_nodes=true;
    const p=m.node_tree.nodes.get('Principled BSDF');
    p.inputs.get('Base Color').default_value=[...palette[g.key],1]; p.inputs.get('Roughness').default_value=.94;
  }
  mesh.materials.append(m);
  C.scene.collection.objects.link(D.objects.new(name,mesh));
}
return Array.from(groups.keys());
