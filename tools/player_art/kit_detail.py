"""Reproject color and normal detail from Z's 4K Blender kit maps.

Pass a directory containing master JSON dumps and the extracted -0/-1 JPEGs,
then the output asset directory. The body receiver stays the verified low-size
mesh; reprojecting keeps hardware skinning and transparent jersey ink intact.
"""
from pathlib import Path
import json
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt

W, H = 320, 256
source, out = map(Path, sys.argv[1:3])

def mask(t, a, b):
    u = ((t-a)/(b-a)).clip(0,1)
    return u*u*(3-2*u)

def smooth_valid(value, weight, sigma):
    return gaussian_filter(value*weight, sigma)/np.maximum(1e-6,gaussian_filter(weight,sigma))

def sample(im, uv):
    h,w=im.shape
    sx=(uv[...,0]*(w-1)).clip(0,w-1); sy=(uv[...,1]*(h-1)).clip(0,h-1)
    x=sx.astype(int); y=sy.astype(int); tx=sx-x; ty=sy-y
    side=(x+1).clip(0,w-1); down=(y+1).clip(0,h-1)
    return (im[y,x]*(1-tx)+im[y,side]*tx)*(1-ty)+(im[down,x]*(1-tx)+im[down,side]*tx)*ty

def view(doc, maps, front):
    a=doc['attrs']; p=np.array(a['POSITION']).reshape(-1,3); uv=np.array(a['TEXCOORD_0']).reshape(-1,2)
    ids=np.array(doc['indices']).reshape(-1,3)
    screen=np.stack([(p[:,0]+.46)/.92*(W-1),(1.58-p[:,1])/.62*(H-1)],axis=-1)
    depth=np.full((H,W),-np.inf); projected=np.zeros((H,W,2))
    for tri in ids:
        t=screen[tri]; z=p[tri,2]*(1 if front else -1)
        low=np.floor(t.min(axis=0)).astype(int).clip([0,0],[W-1,H-1]); high=np.ceil(t.max(axis=0)).astype(int).clip([0,0],[W-1,H-1]);
        if np.any(low>=high): continue
        u,v=t[1]-t[0], t[2]-t[0]; determinant=u[0]*v[1]-u[1]*v[0]
        if abs(determinant)<.00001: continue
        sy,sx=np.ogrid[low[1]:high[1]+1,low[0]:high[0]+1]; dx=sx-t[0,0]; dy=sy-t[0,1];
        b=(dx*v[1]-dy*v[0])/determinant; c=(u[0]*dy-u[1]*dx)/determinant; a0=1-b-c
        local=a0*z[0]+b*z[1]+c*z[2]; sub=depth[low[1]:high[1]+1,low[0]:high[0]+1];
        take=(a0>=-.00005)&(b>=-.00005)&(c>=-.00005)&(local>sub)
        sub[take]=local[take]
        uv0=uv[tri]; pos=a0[...,None]*uv0[0]+b[...,None]*uv0[1]+c[...,None]*uv0[2];
        projected[low[1]:high[1]+1,low[0]:high[0]+1][take]=pos[take]
    valid=np.isfinite(depth).astype(float)
    color=sample(maps[0],projected)
    normal=sample(maps[1],projected)
    x,y=np.meshgrid(np.linspace(-.46,.46,W),np.linspace(1.58,.96,H))
    # Keep only residual surface detail so dynamic colors, original team identity
    # and dynamic position/size of numbering cannot be tinted by baked ink.
    light=(color-smooth_valid(color,valid,6.0))*.64
    micro=(normal-smooth_valid(normal,valid,4.0))*.25
    print_zone=(1-mask(np.abs(x),.155,.222))*mask(y,1.03,1.12)*(1-mask(y,1.45,1.53))
    fabric=(1-print_zone)*mask(np.abs(x),.045,.116)*mask(y,.99,1.06)*(1-mask(y,1.507,1.565))
    # Dilate a few samples to suppress seams from different receiver UVs.
    detail=(light+micro).clip(-.11,.11)*fabric
    distances, closest=distance_transform_edt(valid==0,return_indices=True)
    detail=detail[tuple(closest)]*(1-mask(distances,1.,4.))
    return np.rint((.5+detail*3.)*255).clip(0,255).astype(np.uint8)

for gender in ('male','female'):
    tiles=[]
    for team in ('sun-chasers','tide-riders'):
        label=f'{team}-{gender}-4k'
        doc=json.loads((source/(label+'.json')).read_bytes())
        maps=[np.asarray(Image.open(source/(label+f'-{i}.jpg')).convert('L'),dtype=np.float32)/255. for i in range(2)]
        tiles+= [view(doc,maps,k) for k in (True,False)]
    Image.fromarray(np.concatenate(tiles,1),'L').save(out/f'{gender}_kit_detail.webp',format='WEBP',quality=87,method=6)
