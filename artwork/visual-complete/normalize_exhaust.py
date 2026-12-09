#!/usr/bin/env python3
"""Post-process freshly generated ETE flame and light PNGs using native sprite intensity.
Run once after regenerating the atlas/lookup files, not on already corrected assets.
Requires Pillow and NumPy. The vanilla ZIP must contain the original thruster-flame.png
and thruster-light-{1,2}.png from the same game sprite layout.
"""
from pathlib import Path
from zipfile import ZipFile
from PIL import Image
import numpy as np, io, re, argparse
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('vanilla_zip',type=Path)
parser.add_argument('--assets-dir',type=Path,default=Path('assets/graphics/thruster-appearance'))
args=parser.parse_args(); V=args.vanilla_zip
def cap_rgb(rgb, ceiling):
    rgb=rgb.astype(np.uint32); peak=rgb.max(axis=2); limit=np.minimum(peak,ceiling.astype(np.uint32))
    return ((rgb*limit[:,:,None]+(peak//2)[:,:,None])//np.maximum(peak,1)[:,:,None]).astype(np.uint8)
def decode(b):
    im=Image.open(io.BytesIO(b)); assert im.mode=='RGB'; return np.asarray(im)
def encode(a):
    b=io.BytesIO(); Image.fromarray(a,'RGB').save(b,format='PNG',compress_level=4); return b.getvalue()
with ZipFile(V) as z:
    flame=decode(z.read('thruster-flame.png')); ref_light={i:decode(z.read(f'thruster-light-{i}.png')) for i in (1,2)}
assert flame.shape==(832,384,3)
ref_flame_peak=flame.max(2)
row=np.arange(832)
weight=np.clip((row-380)/32,0,1).astype(np.float32); weight=weight*weight*(3-2*weight)
ref_light_peak={i:p.max(2) for i,p in ref_light.items()}
report=[]
def transform(n,b):
    old=decode(b); stem=Path(n).name
    if stem.endswith('-flame.png'):
        assert old.shape==flame.shape
        result=cap_rgb(old,ref_flame_peak)
        result[:,0,:]=0
        assert np.all(result.max(2)<=ref_flame_peak)
        assert np.all(result[:,0]==0)
        assert np.all(result<=old)
        kind='lookup'; framecount=1
    else:
        i=int(re.search(r'-light-([12])\.png$',stem)[1]); native=ref_light_peak[i]
        assert old.shape==ref_light[i].shape==(3328,3072,3)
        result=old.copy()
        for start in range(0,3328,832):
            sl=slice(start+381,start+832)
            pixels=old[sl]; peak=pixels.max(2)
            ceiling=np.floor(peak.astype(np.float32)+(np.minimum(peak,native[sl]).astype(np.float32)-peak.astype(np.float32))*weight[381:,None]+1e-5).astype(np.uint8)
            result[sl]=cap_rgb(pixels,ceiling)
            assert np.array_equal(result[start:start+381],old[start:start+381])
            assert np.all(result[start+412:start+832].max(2)<=native[start+412:start+832])
        assert np.all(result<=old)
        kind='light'; framecount=32
    changed=int(np.count_nonzero(np.any(old!=result,axis=2)))
    return n,encode(result),dict(file=stem,kind=kind,frames=framecount,changed_pixels=changed,peak_before=int(old.max()),peak_after=int(result.max()))

root=args.assets_dir
files=sorted([p for p in root.glob('*-flame.png') if p.name!='resonance-flame.png']+list((root/'complete').glob('*-light-[12].png')))
if len(files)!=63 or sum(p.name.endswith('-flame.png') for p in files)!=21:
    raise SystemExit('Expected 21 flame lookups and 42 light atlases; check the current graphics layout.')
# Complete all calculations before touching the supplied assets.
results=[]
for p in files:
    _,b,stats=transform(str(p),p.read_bytes());results.append((p,b));print(stats['file'],stats['changed_pixels'])
for p,b in results:
    tmp=p.with_suffix('.png.tmp');tmp.write_bytes(b);tmp.replace(p)
print('Corrected',len(files),'PNG files.')
