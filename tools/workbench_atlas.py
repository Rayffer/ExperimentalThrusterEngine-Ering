#!/usr/bin/env python3
"""Regenerate resonant engineering workbench previews from actual frame-0 body layers.
Requires Pillow and numpy. Takes the native thruster atlas ZIP and both ETE graphics ZIPs.
Preserves all core-off cells and the original connector artwork. Does not modify world sprites.
"""
import argparse, io, zipfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

PLANETS=('empty','vulcanus','fulgora','gleba','aquilo')
FAMILIES={frozenset(k.split('+')):v for k,v in {
    'vulcanus+fulgora':'afterburner','vulcanus+gleba':'adaptive-combustion',
    'vulcanus+aquilo':'thermal-overdrive','fulgora+gleba':'bioelectromagnetic-cruise',
    'fulgora+aquilo':'superconductive-acceleration','gleba+aquilo':'propellant-recovery'}.items()}
CONNECTORS=((224,94,123),(93,117,129),(188,135,229),(137,196,228),(149,194,88),(241,166,83))

def read_image(z, suffix):
    ns=[n for n in z.namelist() if n==suffix or n.endswith('/'+suffix)]
    if len(ns)!=1: raise ValueError(f'Expected exactly one {suffix}, got {ns}')
    return Image.open(io.BytesIO(z.read(ns[0]))).convert('RGBA')

def frame(z,suffix):
    im=read_image(z,suffix)
    if im.size!=(2112,2168): raise ValueError(f'Unexpected body atlas size: {suffix} {im.size}')
    return im.crop((0,0,264,542))

def add_reflection(body, reflection):
    # Native additive layer is under the opaque family hardware and resonance core.
    a=np.asarray(body).astype(np.float32); r=np.asarray(reflection).astype(np.float32)
    a[:,:,:3]=np.minimum(255,a[:,:,:3]+r[:,:,:3]*(r[:,:,3:4]/255))
    return Image.fromarray(np.rint(a).astype(np.uint8),'RGBA')

def family(p,q):
    keys=frozenset((p,q))-{'empty'}
    return 'resonance' if not keys else next(iter(keys)) if len(keys)==1 else FAMILIES[keys]

def generate(native, assets, r3):
    orig=read_image(assets,'graphics/gui/engineering-schematic.png')
    assert orig.size==(1582,1776)
    result=orig.copy(); base=frame(native,'thruster-1.png'); core=frame(assets,'complete/resonance-r3-overlay-1.png')
    reflection=frame(r3,'complete/resonance-r3-hull-reflection-1.png')
    hull=add_reflection(base,reflection)
    grid=Image.new('RGBA',(226,296),(30,43,50,255)); d=ImageDraw.Draw(grid)
    for i in range(0,226,10): d.line((i,0,i,295),fill=(53,70,78,255) if i%50==0 else (39,54,61,255))
    for i in range(0,296,10): d.line((0,i,225,i),fill=(53,70,78,255) if i%50==0 else (39,54,61,255))
    renders={}; i=0
    for p in PLANETS:
        for q in PLANETS:
            if p!='empty' and p==q: continue
            for active in (False,True):
                x,y=i%7*226,i//7*296; i+=1
                if not active: continue
                model=family(p,q)
                if model not in renders:
                    body=hull.copy()
                    if model!='resonance': body.alpha_composite(frame(r3,f'complete/{model}-r3-overlay-1.png'))
                    body.alpha_composite(core)
                    renders[model]=body.resize((132,271),Image.Resampling.LANCZOS)
                cell=grid.copy(); cell.alpha_composite(renders[model],(47,12))
                old=np.asarray(orig.crop((x,y,x+226,y+296))); arr=np.array(cell)
                # Connector lines use exact opaque flat colours in the existing atlas.
                mask=np.zeros(old.shape[:2],dtype=bool)
                for color in CONNECTORS: mask |= np.all(old[:,:,:3]==color,axis=2)
                arr[mask]=old[mask]; result.paste(Image.fromarray(arr),(x,y))
    assert i==42 and len(renders)==11
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('--native',type=Path,required=True); p.add_argument('--assets',type=Path,required=True); p.add_argument('--r3',type=Path,required=True); p.add_argument('--output',type=Path,required=True); a=p.parse_args()
    with zipfile.ZipFile(a.native) as n,zipfile.ZipFile(a.assets) as s,zipfile.ZipFile(a.r3) as r: generate(n,s,r).save(a.output,optimize=True)
if __name__=='__main__': main()
