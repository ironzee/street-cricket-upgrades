"""Bake verified Beach Cricket render geometry onto Rooftop XI's existing rig.
Run decode.mjs from the same working directory first, then pass the output folder.
Only art is converted: game clips and the physical blade/pad remain authoritative.
"""
import gzip
import json
import math
import struct
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
bones = ['hips','spine','head','shL','elL','shR','elR','hipL','knL','hipR','knR','wrL','wrR']

def load(kind):
    return json.loads(Path(f'decoded-{kind}.json').read_text())

def mat(raw):
    return np.array(raw).reshape((4,4)).T

def to_world(node, surface):
    xyz = np.array(surface['attrs']['POSITION']).reshape(-1,3)
    normal = np.array(surface['attrs']['NORMAL']).reshape(-1,3)
    m = mat(node['matrix']) if 'bind' not in node else mat(node['bind'][0]) @ mat(node['bind'][1])
    return xyz @ m[:3,:3].T + m[:3,3], normal @ np.linalg.inv(m[:3,:3])

def rgb8(a):
    return np.clip(np.rint(a*255),0,255).astype('u1')

def write(key, pos, norm, uv, color, joint, weight, ix, uv2=None):
    norm = norm / np.maximum(1e-6, np.linalg.norm(norm,axis=1))[:,None]
    if not (len(pos)==len(norm)==len(uv)==len(color)==len(joint)==len(weight) and len(pos)<65536 and ix.max()<len(pos)):
        raise ValueError(key)
    vertex = np.dtype([('p','<i2',3),('n','i1',3),('uv','<u2',2),('c','u1',4),('uv2','u1',2),('j','u1',4),('w','u1',4)])
    data = np.empty(len(pos),dtype=vertex)
    data['p'] = np.rint(pos*10000).astype('<i2')
    data['n'] = np.rint(norm*127).astype('i1')
    data['uv'] = np.rint(np.mod(uv,1.000002).clip(0,1)*65535).astype('<u2')
    data['c'] = rgb8(color)
    data['uv2'] = 0 if uv2 is None else rgb8(uv2)
    data['j'] = joint
    data['w'] = rgb8(weight)
    with (out/f'{key}.rxm').open('wb') as f:
        f.write(gzip.compress(struct.pack('<4sII',b'RXM1',len(pos),len(ix))+data.tobytes()+ix.reshape(-1,3)[:,[0,2,1]].astype('<u2').tobytes(),mtime=0))

def bytes_for(pos, n, idx):
    joint = np.zeros((len(pos),4),dtype=np.uint8); joint[:,0]=idx
    weight = np.zeros((len(pos),4)); weight[:,0]=1
    return joint, weight

def encode_palette(slot, shade=1, tex=0, special=0):
    count = len(slot)
    return np.stack([slot/16, np.broadcast_to(shade,count), np.broadcast_to(tex,count), np.broadcast_to(special,count)],axis=1)

def spine_arm_group(name):
    if name.endswith(('_r','_l')) or '_r_' in name or '_l_' in name:
        side = 'R' if name.endswith('_l') or '_l_' in name else 'L'  # same geometric side in both authoring rigs
        if name.startswith('upperarm'): return 'sh'+side
        if name.startswith('lowerarm'): return 'el'+side
        if name.startswith(('thigh',)): return 'hip'+side
        if name.startswith(('calf','foot','ball')): return 'kn'+side
        if name.startswith(('hand','index','middle','ring','pinky','thumb')): return 'wr'+side
    if name in ('root','pelvis'): return 'hips'
    if name == 'Head': return 'head'
    return 'spine'

def body(kind, key, mesh, hands=False):
    model=load(kind); node=model[mesh]; s=node['surfaces'][0]; a=s['attrs']; p0,n0=to_world(node,s)
    joints=np.array(a['JOINTS_0'],int).reshape(-1,4); w0=np.array(a['WEIGHTS_0']).reshape(-1,4)
    p=np.zeros_like(p0); nm=np.zeros_like(n0); w=np.zeros((len(p),len(bones)))
    for j,name in enumerate(node['joints']):
        k=spine_arm_group(name); at=bones.index(k); mask=(w0*(joints==j)).sum(1)
        if not np.any(mask): continue
        w[:,at]+=mask
        q=p0.copy(); n=n0.copy()
        if k.startswith(('sh','el','wr')):
            r=k[-1]=='R'; side=1 if r else -1
            # Fold the T-pose onto the target rig's down pose before rebinding.
            src={'sh':'upperarm','el':'lowerarm','wr':'hand'}[k[:2]]+('_l' if r else '_r')
            start=mat(model[src]['matrix'])[:3,3]; q-=start
            ang=-side*(math.pi/2-.09); c=math.cos(ang); sn=math.sin(ang)
            stretch={'sh':1.18,'el':1.0,'wr':.96}[k[:2]]
            rot=np.array([[c,-sn,0],[sn,c,0],[0,0,1]])
            target={'sh':(.20,1.48),'el':(.225,1.22),'wr':(.25,.95)}[k[:2]]
            q[:,0]*=stretch; q=q@rot.T+[side*target[0],target[1],0]
            n[:,0]/=stretch; n=n@rot.T
        else:
            q[:,1]=np.interp(q[:,1],[-.1,0,.53,.92,1.44,1.57,1.9],[-.1,0,.50,.92,1.48,1.58,1.91])
            q[:,2]*=.86
        p+=q*mask[:,None]; nm+=n*mask[:,None]
    denom=np.maximum(w.sum(1),1e-6)[:,None]; p/=denom; nm/=denom
    pick=np.argsort(-w,axis=1)[:,:4]; weights=np.take_along_axis(w,pick,axis=1); weights/=np.maximum(weights.sum(1),1e-5)[:,None]
    x,y,z=p0.T
    uv=np.array(a.get('TEXCOORD_0',np.zeros(len(p)*2))).reshape(-1,2)
    shade=np.ones(len(p))
    if not hands:
        image=np.array(Image.open(f'texture-{kind}-{s["texture"]}.webp').convert('RGB'))/255
        h,wi,_=image.shape
        tex=image[(uv[:,1]*(h-1)).astype(int)%h,(uv[:,0]*(wi-1)).astype(int)%wi]
        shade=.74+.26*tex.mean(1)
    tri=np.array(s['indices']).reshape(-1,3)
    # Bake the original, unposed position into UVs for the kit and neck cut.
    # Keeping the coordinates continuous gives crisp jersey edges even as the rig poses.
    if hands:
        color=encode_palette(np.full(len(p),5),.87)
    else:
        color=np.ones((len(p),4))
    rest_uv=np.stack([.5+x/2.,(1.9-y)/2.],axis=1).clip(0,1)
    depth=np.clip((z+.3)/.6,0,1)
    write(key,p,nm,rest_uv,color,pick,weights,tri.ravel(),np.stack([shade,depth],1))

def part(kind,name,key,slot=None,transform=None,mesh_skin=False):
    node=load(kind)[name]; pos=[]; norm=[]; uv=[]; cols=[]; ix=[]; offset=0
    for s in node['surfaces']:
        p,n=to_world(node,s)
        if transform: p,n=transform(p,n)
        a=s['attrs']; z=np.zeros(len(p)); t=s['texture']
        if kind=='heads':
            image=Image.open(f'texture-{kind}-{t}.webp').convert('RGB'); image.thumbnail((512,256)); image.save(out/f'{key}.webp',quality=86,method=6)
            col=encode_palette(z, np.ones(len(p)),np.ones(len(p)))
        elif kind=='hair': col=encode_palette(np.ones(len(p)), .92)
        elif callable(slot): col=slot(s,len(p))
        elif slot is not None: col=encode_palette(z+slot)
        else: col=np.tile(s['color'],(len(p),1))
        pos.append(p); norm.append(n); cols.append(col)
        uv.append(np.array(a.get('TEXCOORD_0',np.zeros(len(p)*2))).reshape(-1,2))
        ix.append(np.array(s['indices'])+offset);offset+=len(p)
    p=np.concatenate(pos); n=np.concatenate(norm); uv=np.concatenate(uv); color=np.concatenate(cols); ix=np.concatenate(ix)
    uv2=np.stack([((p[:,1]+.09)/.2).clip(0,1),np.zeros(len(p))],axis=1) if kind=='heads' else None
    joint, weight=bytes_for(p,n,0)
    write(key,p,n,uv,color,joint,weight,ix,uv2)

def tx(scale=(1,1,1), shift=(0,0,0)):
    return lambda p,n:(p*np.array(scale)+shift,n/scale)

def bat(p,n):
    # Upstream wood is -Y. Align its blade to the exact existing physical volume.
    def axis(a): return a[:,[0,2,1]] * [1.06, 0.69, -0.873]
    return axis(p)+[0, .0105,.036], axis(n)

def head_fit(p,n):
    # Tuck the long donor neck inside the existing collar. The face itself
    # remains unchanged; its details use the original CC0 texture.
    neck=np.clip((p[:,1]+.065)/.1,0,1)
    p[:,0]*=.76+.275*neck
    p[:,2]*=.67+.35*neck
    return p*[1.,.96,1.]+[0,-.019,.008],n

for kind in ('male','female'):
    body(kind,kind,'body_lod0')
    part('heads',kind+'Head',kind+'_head',transform=head_fit)
body('male','bat_hands','batting_hands',hands=True)
for style in ['Swept','Ponytail','Fringe','Bob']:
    part('hair',style,style.lower(),transform=tx((1.02,.98,1.02)))
part('2027-player-cap','baseball-cap_body','cap',8,tx((1.03,1.,1.03),(0,-.045,0)))
part('helmet','helmet','helmet',lambda s,n: encode_palette(np.full(n,8 if s['mat']=='navy' else 9), .58 if s['mat']=='navy' else .66), tx((1.05,1.,1.03)))
part('umpire-hat','hat','umpire_hat',transform=tx((1.03,1.,1.03),(0,-.01,0)))
part('bat','bat','bat',transform=bat)
part('cricket-boots','boot','boot',transform=tx((1.22,1.05,1.12),(0,-.385,.035)))
part('pads','pad_l','pad_bat',transform=tx((.83,.62,1.),(0,-.10,.064)))
part('pads','keeper_pad_l','pad_keeper',transform=tx((.86,.64,1.03),(0,-.10,.065)))
for side in ('l','r'):
    # Same physical side convention as the body; fold the socket into the down pose.
    sign=1 if side=='l' else -1
    def glove(p,n,sign=sign):
        p=p-[sign*.093125,0,0]
        def r(a): return a[:,[1,0,2]] * [sign,-sign,1]
        return r(p)*.82,r(n)
    part('keeping-gloves','glove_'+side,'keeper_'+side,transform=glove)

font=ImageFont.truetype(str(Path(__file__).parents[2]/'fonts/Bungee-Regular.ttf'),48)
print_image=Image.new('RGBA',(64*11,64)); draw=ImageDraw.Draw(print_image)
for i in range(11):
    draw.text((64*i+32,31),str(i+1),font=font,fill='#fff3d9',stroke_fill='#172b38',stroke_width=2,anchor='mm')
print_image.save(out/'shirt_numbers.png',optimize=True)
