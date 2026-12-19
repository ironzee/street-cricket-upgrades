"""Bake Ironzee's GLB pack into quantized visual-only rooftop meshes.
Usage: python build.py <folder containing the 27 GLBs> <output folder>
Requires Python, NumPy, Pillow. No GLB loader runs in the game.
"""
from collections import defaultdict
from pathlib import Path
import argparse
import gzip
import hashlib
import io
import json
import struct
import numpy as np
from PIL import Image

p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('out',type=Path);opt=p.parse_args();opt.out.mkdir(parents=True,exist_ok=True)
SCALE=700.

def trs(n):
    if 'matrix' in n:return np.asarray(n['matrix']).reshape((4,4)).T
    m=np.eye(4);x,y,z,w=n.get('rotation',[0,0,0,1]);
    m[:3,:3]=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*n.get('scale',[1,1,1]); m[:3,3]=n.get('translation',[0,0,0]);return m

def oct_encode(norm):
    norm=norm/np.maximum(np.abs(norm).sum(1)[:,None],1e-12)
    a=norm[:,:2].copy(); back=norm[:,2]<0
    a[back]=(1-np.abs(a[back][:,::-1]))*np.where(a[back]>=0,1,-1)
    return np.rint(a*127).astype('i1')

def decode(path,num):
    b=path.read_bytes(); jn=struct.unpack_from('<I',b,12)[0]; d=json.loads(b[20:20+jn]); buf=memoryview(b)[28+jn:]; groups=defaultdict(list); nodes=d['nodes']; mats=d['materials']; loc={}; parent={ci:i for i,n in enumerate(nodes) for ci in n.get('children',[])}
    def world(i):
        if i not in loc: loc[i]=(world(parent[i]) if i in parent else np.eye(4))@trs(nodes[i]);
        return loc[i]
    def view(i):
        v=d['bufferViews'][i]; start=v.get('byteOffset',0);return buf[start:start+v['byteLength']]
    def acc(i):
        a=d['accessors'][i]; typ={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1',5122:'<i2'}[a['componentType']]; dims={'MAT4':16,'VEC4':4,'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]; v=d['bufferViews'][a['bufferView']]; buf0=view(a['bufferView']); dt=np.dtype(typ); step=v.get('byteStride',dims*dt.itemsize)
        data=np.ndarray((a['count'],dims),dtype=dt,buffer=buf0,offset=a.get('byteOffset',0),strides=(step,dt.itemsize));return data
    tex={}
    def image(i):
        if i not in tex:
            idx=d['textures'][i]['source']; tex[i]=np.asarray(Image.open(io.BytesIO(view(d['images'][idx]['bufferView']))).convert('RGB'))
        return tex[i]
    for ni,n in enumerate(nodes):
        if 'mesh' not in n:continue
        name=n.get('name',''); matrix=world(ni)
        if 'Chest print' in name:
            mat0=mats[d['meshes'][n['mesh']]['primitives'][0]['material']]
            ti=mat0['pbrMetallicRoughness']['baseColorTexture']['index']
            ii=d['textures'][ti]['source']; raw=io.BytesIO(view(d['images'][ii]['bufferView']))
            badge=Image.open(raw).convert('RGBA').resize((128,128),Image.Resampling.LANCZOS)
            badge.save(opt.out/f'{num:02d}-chest.rwebp','WEBP',lossless=True,method=6)
            continue
        for primitive in d['meshes'][n['mesh']]['primitives']:
            ids=acc(primitive['indices']).ravel().reshape(-1,3)
            a=primitive['attributes']; pos=acc(a['POSITION']); normal=acc(a['NORMAL']); wm=matrix
            if 'skin' in n:
                skin=d['skins'][n['skin']]; joint_ids=acc(a['JOINTS_0']); weights=acc(a['WEIGHTS_0']); inverse=acc(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
                joint_world=np.stack([world(j) for j in skin['joints']]); skin_xf=joint_world@inverse
                if 23<=num<=26:
                    # Static spectator poses: lower each arm from bind pose.
                    for side in ('L','R'):
                        selected=[k for k,i in enumerate(skin['joints']) if nodes[i]['name'] in [f'{prefix}.{side}' for prefix in ('upper_arm','forearm','hand')]]
                        if len(selected)!=3:continue
                        pivot=joint_world[selected[0],:3,3]; thumb=joint_world[selected[2],:3,3]; sgn=np.sign(thumb[0]-pivot[0]); angle=-sgn*(1.22 if (num+ord(side))%2==0 else 1.33); c=np.cos(angle); s=np.sin(angle)
                        pose=np.eye(4); pose[:3,:3]=[[c,-s,0],[s,c,0],[0,0,1]]; pose[:3,3]=pivot-pose[:3,:3]@pivot
                        skin_xf[selected]=pose@skin_xf[selected]
                mixed=(skin_xf[joint_ids]*weights[:,:,None,None]).sum(1)
                pos=np.einsum('nij,nj->ni',mixed[:,:3,:3],pos)+mixed[:,:3,3];normal=np.einsum('nij,nj->ni',mixed[:,:3,:3],normal)
            else:
                pos=pos@wm[:3,:3].T+wm[:3,3];normal=normal@np.linalg.inv(wm[:3,:3]);
            m=mats[primitive['material']]; pbr=m.get('pbrMetallicRoughness',{}); ext=pbr.get('baseColorTexture'); factor=np.asarray(pbr.get('baseColorFactor',[1,1,1,1])[:3]); rgb=np.tile(factor,(len(pos),1))*255
            if ext and 'TEXCOORD_0' in a:
                uv=acc(a['TEXCOORD_0']); im=image(ext['index']); h,w=im.shape[:2];
                rgb=im[np.clip((uv[:,1]*h).astype(int),0,h-1),np.clip((uv[:,0]*w).astype(int),0,w-1)]*factor
            # Painted texture hues survive. Small grain is quantized for compression.
            rgb=(np.round(rgb/12)*12).clip(0,255).astype('u1')
            key='base'
            if 'FACE_swap_this_mesh' in name:key='face'
            elif max(m.get('emissiveFactor',[0,0,0]))>.15:key='light'
            groups[key].append((pos,normal,rgb,ids))
    return groups,hashlib.sha256(b).hexdigest()

def pack(group):
    parts=[]; face=[]; base=0
    for xyz,norm,rgb,ids in group:
        xyz=np.rint(xyz*SCALE).astype('<i2'); norm=oct_encode(norm)
        flat=np.column_stack([xyz,norm,rgb]); parts.append(flat); face.append(ids+base);base+=len(xyz)
    verts=np.concatenate(parts); ids=np.concatenate(face);
    # Weld equivalent vertices while preserving first-use ordering for gzip.
    uniq,first,inv=np.unique(verts,axis=0,return_inverse=True,return_index=True); reorder=np.argsort(first); back=np.empty_like(reorder);back[reorder]=np.arange(len(first)); verts=uniq[reorder]; ids=back[inv[ids]]
    ids=ids[(ids[:,0]!=ids[:,1])&(ids[:,0]!=ids[:,2])&(ids[:,1]!=ids[:,2])]; ids=ids[:,[0,2,1]];
    col, color=np.unique(verts[:,5:].astype('u1'),axis=0,return_inverse=True); wide=len(col)>255
    counts=struct.pack('<4sIIH',b'ZPM1',len(verts),len(ids)*3,len(col));
    chunks=[counts]+[verts[:,i].astype('<i2').tobytes() for i in range(3)]+[verts[:,i].astype('i1').tobytes() for i in (3,4)]+[col.tobytes(),color.astype('<u2' if wide else 'u1').tobytes(),ids.astype('<u2').tobytes()]
    return gzip.compress(b''.join(chunks),mtime=0),len(verts),len(ids),verts[:,:3].min(0)/SCALE,verts[:,:3].max(0)/SCALE

rows=['file\tbytes\tsha256\truntime_keys\tencoded_bytes']
for path in sorted(opt.source.glob('*.glb')):
    key=path.name[:2]; g,h=decode(path,int(key)); ns=[]; tot=0
    for k,group in sorted(g.items()):
        data,verts,tris,lo,hi=pack(group); name=key+{'base':'','face':'f','light':'e'}[k]; (opt.out/f'{name}.zpm').write_bytes(data);ns.append(name);tot+=len(data)
        print(name,len(data),verts,tris,np.round(lo,2),np.round(hi,2))
    chest=opt.out/f'{key}-chest.rwebp'
    if chest.is_file():
        ns.append(chest.name)
        tot+=chest.stat().st_size
    rows.append(f'{path.name}\t{path.stat().st_size}\t{h}\t{",".join(ns)}\t{tot}')
(Path(__file__).parent/'source-audit.tsv').write_text('\n'.join(rows)+'\n')
