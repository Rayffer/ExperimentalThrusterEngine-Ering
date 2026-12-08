"""Crimson accents for R3 only. Preserve black, alpha-free lookup layout and native geometry."""
from pathlib import Path
import numpy as np
from PIL import Image
CRIMSON=np.array([1.0,0.12,0.34],dtype=np.float32)
START_Y=412 # OY + 345, below the central synergy mounting bay

def mix(rgb, amount):
    rgb=np.asarray(rgb,dtype=np.float32)
    peak=rgb.max(axis=-1,keepdims=True)
    return np.clip(np.rint(rgb*(1-amount)+peak*CRIMSON*amount),0,255).astype(np.uint8)

SOFTER={"aquilo","adaptive-combustion","thermal-overdrive"}
def strength(model):
    return .65 if model in SOFTER else 1.

def flame_lookup(rgb,pure=False,model=None):
    rgb=np.asarray(rgb,dtype=np.float32)
    peak=rgb.max(axis=-1,keepdims=True)
    chroma=(peak-rgb.min(axis=-1,keepdims=True))/np.maximum(peak,1)
    # Tint the bright plasma much more strongly; retain the family hue in saturated bands.
    amount=0.28+0.22*(1-chroma)**1.5
    if pure: amount=np.minimum(amount+0.12,0.62)
    return mix(rgb,amount*strength(model))

def nozzle_light(rgb,pure=False,model=None):
    ar=np.array(rgb,dtype=np.uint8,copy=True)
    region=ar[START_Y:]
    y=np.arange(len(region),dtype=np.float32)[:,None,None]
    # Stronger at the throat, fades into the local exhaust light; smooth onset.
    amount=(0.20+0.24*np.exp(-y/105))*np.clip(y/22,0,1)
    if pure: amount*=1.18
    region[:]=mix(region,amount*strength(model))
    return ar

def write_lookups(root):
    for p in sorted(root.glob('*-flame.png')):
        if p.name.endswith('-r3-flame.png'): continue
        with Image.open(p) as im:
            out=flame_lookup(np.asarray(im.convert('RGB')),p.name=='resonance-flame.png',p.name.removesuffix('-flame.png'))
        Image.fromarray(out,'RGB').save(p.with_name(p.name.replace('-flame.png','-r3-flame.png')),compress_level=7)

if __name__=='__main__':
    write_lookups(Path(__file__).resolve().parents[2]/'assets/graphics/thruster-appearance')
