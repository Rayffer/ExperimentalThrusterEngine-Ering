"""G01: resonant hardware and shared hull spill; S04 light files are read-only."""
import argparse, io, zipfile
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt
from PIL import Image, ImageDraw
W,H=264,542; LW,LH=384,832
FAMILIES=('vulcanus','fulgora','gleba','aquilo','afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery')
YY,XX=np.mgrid[:H,:W]
def read(z,stem):
    n=next(n for n in z.namelist() if n.endswith('/complete/'+stem+'.png'))
    return np.array(Image.open(io.BytesIO(z.read(n))).convert('RGBA'))
def frame(a,k,w=W,h=H):
    x,y=k%8*w,k//8*h
    return a[y:y+h,x:x+w]
def generate(assets,r3,out,preview=None):
    out=Path(out);out.mkdir(parents=True,exist_ok=True)
    a=zipfile.ZipFile(assets); r=zipfile.ZipFile(r3); previews={}
    for sheet in (1,2):
        c=read(a,f'resonance-r3-overlay-{sheet}'); light=read(r,f'resonance-r3-light-{sheet}')
        assert c.shape==(4*H,8*W,4) and light.shape==(4*LH,8*LW,4)
        hull=np.zeros_like(c); weights=[]
        for k in range(32):
            core=frame(c,k); ca=core[:,:,3]/255.; dist=distance_transform_edt(ca<.7)
            near=np.exp(-(dist/90)**2)
            vertical=np.clip((218-YY)/23,0,1)*np.clip((YY-55)/15,0,1)
            inboard=.35+.65*np.clip((115-np.abs(XX-131.5))/60,0,1)
            # Native sprites share shift and scale; crop light into body coordinates.
            l=frame(light,k,LW,LH)[145:145+H,60:60+W,:3]/255.
            signal=np.max(l,axis=2); support=np.clip((signal-.035)/.42,0,1)**.85
            fade=np.clip((270-YY)/55,0,1)*np.clip((XX-13)/20,0,1)*np.clip((250-XX)/20,0,1)
            spill=support*np.exp(-(dist/115)**2)*fade*(1-ca)
            h=frame(hull,k); h[:,:,:3]=np.rint(spill[:,:,None]*np.array([56,8,22])).astype(np.uint8)
            h[:,:,3]=np.where(np.any(h[:,:,:3]>0,axis=2),255,0)
            assert not h[270:].any() and not h[:,:13].any() and not h[:,250:].any()
            weights.append((ca,dist,near,vertical,inboard))
        Image.fromarray(hull).save(out/f'resonance-r3-hull-reflection-{sheet}.png',compress_level=6)
        for name in FAMILIES:
            orig=read(a,f'{name}-overlay-{sheet}'); res=orig.copy(); assert orig.shape==c.shape
            for k,(ca,dist,near,vertical,inboard) in enumerate(weights):
                f=frame(orig,k); dest=frame(res,k); rgb=f[:,:,:3]/255.; fa=f[:,:,3]/255.
                valid=(fa>=.96)&(ca<.02)&(YY<218)&(YY>55)
                lum=rgb@np.array([.2126,.7152,.0722]); metal=.38+.62*np.clip((lum-.04)/.45,0,1)
                # Accepted Subtle look from 0.1.1 on upper hardware.
                w=np.clip(near*vertical*inboard*metal*1.6,0,1)*valid*.24
                target=rgb+(1-rgb)*np.array([.86,.075,.22]);target[:,:,1]=rgb[:,:,1]*.83+.025*(1-rgb[:,:,1])
                primary=rgb+(target-rgb)*w[:,:,None]
                eligible=(fa>=.96)&(ca<.02)&(YY<292)
                secondary=np.exp(-(dist/115)**2)*np.clip((292-YY)/45,0,1)*metal*eligible*(1-np.clip(w/.24,0,1))*.095
                result=primary+(1-primary)*secondary[:,:,None]*np.array([.86,.075,.22])
                dest[:,:,:3]=np.rint(np.clip(result,0,1)*255).astype(np.uint8)
                assert np.array_equal(dest[:,:,3],f[:,:,3]) and np.array_equal(dest[fa<.96],f[fa<.96])
                assert np.array_equal(dest[ca>=.02],f[ca>=.02]) and np.array_equal(dest[292:],f[292:])
                if sheet==1 and k==0:previews[name]=(f.copy(),dest.copy(),frame(c,k).copy(),frame(hull,k).copy())
            assert np.any(res!=orig)
            Image.fromarray(res).save(out/f'{name}-r3-overlay-{sheet}.png',compress_level=6)
            print(sheet,name,flush=True)
    if preview:
        board=Image.new('RGB',(3*264,340),(37,39,42)); d=ImageDraw.Draw(board)
        f,g,c,h=previews['thermal-overdrive']
        for j,(label,s) in enumerate([('Original hardware',f),('G01 hardware',g),('Hull spill mask (amplified)',h)]):
            base=Image.new('RGBA',(W,H),(37,39,42,255)); im=Image.fromarray(s)
            if j<2: base=Image.alpha_composite(Image.alpha_composite(base,im),Image.fromarray(c))
            else: base=Image.fromarray(np.uint8(np.clip(s[:,:,:3].astype(float)*5,0,255))).convert('RGBA')
            board.paste(base.crop((0,0,W,310)).convert('RGB'),(j*W,25));d.text((j*W+8,7),label,fill='white')
        board.save(preview)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('assets');p.add_argument('r3');p.add_argument('out');p.add_argument('--preview');a=p.parse_args();generate(a.assets,a.r3,a.out,a.preview)
