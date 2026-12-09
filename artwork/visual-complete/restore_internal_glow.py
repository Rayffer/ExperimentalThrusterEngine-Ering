#!/usr/bin/env python3
"""Restore missing native engine light, protecting custom hardware and tinted nozzle.
Usage: python restore_internal_glow.py vanilla.zip core-assets.zip r3-assets.zip output_dir [--models ...]
Requires Pillow, NumPy, SciPy. Source archives are never modified.
"""
from pathlib import Path
from zipfile import ZipFile
from io import BytesIO
import argparse,json
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt
W,H=384,832; BW,BH=264,542; BX,BY=63,67
# Exact native body/light alignment used by nozzle_mask.py. Stop before its protected zone.
FADE_START,FADE_END=340,370
MARGIN,FEATHER=8,16
MODELS=['adaptive-combustion', 'afterburner', 'aquilo', 'bioelectromagnetic-cruise', 'fulgora', 'gleba', 'propellant-recovery', 'superconductive-acceleration', 'thermal-overdrive', 'vulcanus', 'adaptive-combustion-r3', 'afterburner-r3', 'aquilo-r3', 'bioelectromagnetic-cruise-r3', 'fulgora-r3', 'gleba-r3', 'propellant-recovery-r3', 'resonance-r3', 'superconductive-acceleration-r3', 'thermal-overdrive-r3', 'vulcanus-r3']
LABELS=dict(zip(['superconductive-acceleration','propellant-recovery','thermal-overdrive','thermal-overdrive-r3'],['Aurora','Endurance','Janus','Janus R3']))
def smooth(x):
    x=np.clip(x,0,1);return x*x*(3-2*x)
def read(z,tail,mode,size):
    names=[n for n in z.namelist() if n==tail or n.endswith('/'+tail)]
    assert len(names)==1,(tail,names)
    im=Image.open(BytesIO(z.read(names[0])))
    assert im.mode==mode and im.size==size,(tail,im.mode,im.size)
    return np.array(im)
def frame(a,i,w,h):
    y,x=divmod(i,8);return a[y*h:(y+1)*h,x*w:(x+1)*w]
def protection(overlays):
    alpha=np.zeros((H,W),np.uint8)
    for o in overlays:
        a=alpha[BY:BY+BH,BX:BX+BW];np.maximum(a,o[:,:,3],out=a)
    covered=alpha>0
    free=smooth((distance_transform_edt(~covered)-MARGIN)/FEATHER) if covered.any() else np.ones((H,W))
    upper=1-smooth((np.arange(H)[:,None]-FADE_START)/(FADE_END-FADE_START))
    return (free*upper).astype(np.float32),covered
def restore(native,current,weight):
    n=native.astype(np.float32);c=current.astype(np.float32)
    out=np.rint(c+np.maximum(n-c,0)*weight[:,:,None]).clip(0,255).astype(np.uint8)
    assert np.array_equal(out[weight==0],current[weight==0])
    assert np.array_equal(out[FADE_END:],current[FADE_END:])
    assert np.all(out>=current) and np.all(out<=np.maximum(native,current))
    assert np.array_equal(out[weight==1],np.maximum(native,current)[weight==1])
    return out
def composite(body,overlays,light,r3):
    b=Image.new('RGBA',(W,H));body=body.copy()
    if r3:
        body[:,:,1]=np.rint(body[:,:,1]*.82).astype(np.uint8);body[:,:,2]=np.rint(body[:,:,2]*.86).astype(np.uint8)
    b.alpha_composite(Image.fromarray(body),(BX,BY))
    for o in overlays:b.alpha_composite(Image.fromarray(o),(BX,BY))
    # Illustrative dark platform; not Factorio's lighting renderer.
    a=np.asarray(b).astype(np.float32);rgb=a[:,:,:3]*(a[:,:,3:]/255)*.14
    return Image.fromarray(np.rint(np.clip(rgb+light.astype(np.float32),0,255)).astype(np.uint8))
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('vanilla',type=Path);p.add_argument('core',type=Path);p.add_argument('r3',type=Path);p.add_argument('out',type=Path);p.add_argument('--models',nargs='+',default=MODELS);args=p.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    report={};previews={}
    with ZipFile(args.vanilla) as v, ZipFile(args.core) as c, ZipFile(args.r3) as r:
        for f in (1,2):
            native=read(v,f'thruster-light-{f}.png','RGB',(W*8,H*4));body=read(v,f'thruster-{f}.png','RGBA',(BW*8,BH*4))
            for stem in args.models:
                r3=stem.endswith('-r3');model=stem[:-3] if r3 else stem
                overlays=[]
                if model!='resonance':overlays.append(read(c,f'{model}-overlay-{f}.png','RGBA',(BW*8,BH*4)))
                if r3:overlays.append(read(c,f'resonance-r3-overlay-{f}.png','RGBA',(BW*8,BH*4)))
                current=read(r if r3 else c,f'{stem}-light-{f}.png','RGB',(W*8,H*4));result=np.empty_like(current)
                stats=report.setdefault(stem,dict(frames=0,changed_pixels=0,protected_pixels=0,free_before=0,free_after=0,free_native=0))
                for i in range(32):
                    of=[frame(o,i,BW,BH) for o in overlays];weight,covered=protection(of)
                    old=frame(current,i,W,H);n=frame(native,i,W,H);out=restore(n,old,weight)
                    assert np.array_equal(out[covered],old[covered])
                    frame(result,i,W,H)[:]=out
                    stats['frames']+=1;stats['changed_pixels']+=int(np.any(out!=old,2).sum());stats['protected_pixels']+=int((weight==0).sum())
                    free=(weight==1)&(n.max(2)>0)
                    for key,a in [('free_before',old),('free_after',out),('free_native',n)]:stats[key]+=int(a.max(2)[free].sum())
                    if f==1 and i==0:
                        b=frame(body,i,BW,BH);previews[stem]=[composite(b,[],n,False),composite(b,of,old,r3),composite(b,of,out,r3),Image.fromarray(np.rint(weight*255).astype(np.uint8)).convert('RGB')]
                Image.fromarray(result).save(args.out/f'{stem}-light-{f}.png',compress_level=3)
                print(stem,f,'verified',flush=True)
    canvas=Image.new('RGB',(4*205,len(args.models)*465),(15,15,18));d=ImageDraw.Draw(canvas)
    for row,stem in enumerate(args.models):
        for col,(im,title) in enumerate(zip(previews[stem],['Vanilla','Actual','Recuperado','Zona recuperable'])):
            x=col*205;y=row*465;d.text((x+4,y+6),LABELS.get(stem,stem)+' / '+title,fill=(235,235,235));canvas.paste(im.resize((192,416),Image.Resampling.LANCZOS),(x+6,y+28))
    canvas.save(args.out.parent/'glow-comparison.png')
    (args.out.parent/'validation.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report,indent=2))
if __name__=='__main__':main()
