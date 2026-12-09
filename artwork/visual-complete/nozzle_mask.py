#!/usr/bin/env python3
"""Apply ETE tinted nozzle protection once after normalize_exhaust.py.
Requires Pillow, NumPy and SciPy. Do not apply twice to the same light atlas.
The vanilla ZIP must contain original body and light PNGs.
"""
from pathlib import Path
from zipfile import ZipFile
from io import BytesIO
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import binary_fill_holes,distance_transform_edt
W,H=384,832; BW,BH=264,542
# Both animations at scale 0.5; body shift by_pixel(1.5,-39), light shift zero.
BX,BY=63,67
TOP0,TOP1=370,400

def smooth(x):
 x=np.clip(x,0,1);return x*x*(3-2*x)

def frame_masks(body):
 alpha=np.zeros((H,W),np.uint8);alpha[BY:BY+BH,BX:BX+BW]=body[:,:,3]
 geometry=binary_fill_holes(alpha>0)
 dist=distance_transform_edt(~geometry)
 weight=(1-smooth((dist-4)/18))*smooth((np.arange(H)[:,None]-TOP0)/(TOP1-TOP0))
 core=geometry & (np.arange(H)[:,None]>=TOP1)
 assert np.all(weight[core]==1) and np.all(weight[:TOP0+1]==0)
 return weight.astype(np.float32),core

def apply_mask(native,old,weight,core,tint):
 n=native.astype(np.float32);o=old.astype(np.float32)
 if tint:
  peak=n.max(2);op=o.max(2)
  hue=np.divide(o,op[:,:,None],out=np.zeros_like(o),where=op[:,:,None]>0)
  target=np.where(op[:,:,None]>0,hue*peak[:,:,None],n)
  mixed=(1-tint)*n+tint*target;mp=mixed.max(2)
  replacement=np.divide(mixed*peak[:,:,None],mp[:,:,None],out=np.zeros_like(mixed),where=mp[:,:,None]>0)
 else:replacement=n
 result=np.rint(o+(replacement-o)*weight[:,:,None]).clip(0,255).astype(np.uint8)
 assert np.array_equal(result[weight==0],old[weight==0])
 if tint==0:assert np.array_equal(result[core],native[core])
 else:assert np.array_equal(result[core].max(1),native[core].max(1))
 return result

def decode(z,name,mode,size):
 im=Image.open(BytesIO(z.read(name)));assert im.mode==mode and im.size==size,(name,im.mode,im.size);return np.array(im)
def encode(a):
 b=BytesIO();Image.fromarray(a).save(b,format='PNG',compress_level=3);return b.getvalue()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('vanilla_zip',type=Path)
    p.add_argument('--assets-dir',type=Path,default=Path('assets/graphics/thruster-appearance'))
    args=p.parse_args()
    root=args.assets_dir/'complete'
    paths=sorted(root.glob('*-light-[12].png'))
    assert len(paths)==42 and len(list(root.glob('*-light-1.png')))==21 and len(list(root.glob('*-light-2.png')))==21
    generated=[]
    with ZipFile(args.vanilla_zip) as v:
        for f in (1,2):
            body=decode(v,f'thruster-{f}.png','RGBA',(BW*8,BH*4))
            native=decode(v,f'thruster-light-{f}.png','RGB',(W*8,H*4))
            masks=[frame_masks(body[y*BH:(y+1)*BH,x*BW:(x+1)*BW]) for y in range(4) for x in range(8)]
            for path in root.glob(f'*-light-{f}.png'):
                im=Image.open(path); assert im.mode=='RGB' and im.size==(W*8,H*4)
                old=np.array(im); result=np.empty_like(old)
                for i,(weight,core) in enumerate(masks):
                    y,x=divmod(i,8); sl=(slice(y*H,(y+1)*H),slice(x*W,(x+1)*W))
                    result[sl]=apply_mask(native[sl],old[sl],weight,core,.10)
                generated.append((path,encode(result)))
                print('Prepared',path.name,flush=True)
    for path,b in generated:
        tmp=path.with_suffix('.png.tmp');tmp.write_bytes(b);tmp.replace(path)
    print('Protected',len(generated),'atlases with a 10% tint.')

if __name__=='__main__':main()
