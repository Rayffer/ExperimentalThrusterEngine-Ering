#!/usr/bin/env python3
"""Re-occlude the flattened thruster light atlases after rigid animation.
Offline tool. Original separate native/emitter layers are unavailable; recover
local emission from the pre-regression (1.0.7) flattened light sprites.
"""
import argparse, io, json, zipfile, hashlib
from pathlib import Path
import cv2
import numpy as np
from PIL import Image
cv2.setNumThreads(1)
W,H,LW,LH=264,542,384,832
DIR='graphics/thruster-appearance/complete/'
# Approximate light/body registration inferred from hull/nozzle landmarks.
# Small guard band accommodates uncertainty and antialiased edges.
OFF=np.array([60.,68.]); GUARD=(5,9)
COLORS={'V':([1,.58,.15],26),'F':([.72,.45,1],36),'G':([.69,1,.26],36),'A':([.45,.88,1],54),'R':([1,.25,.39],160),'H':([1,.84,.39],150),'T':([.35,1,.89],130)}
FAMILIES={'vulcanus':(None,'V',()),'fulgora':('F',None,()),'gleba':(None,'G',()),'aquilo':('A',None,()),'afterburner':('F','V',('H','V')),'adaptive-combustion':('G','V',('G',)),'thermal-overdrive':('A','V',('V','A')),'bioelectromagnetic-cruise':('F','G',('F','G')),'superconductive-acceleration':('F','A',('F','A')),'propellant-recovery':('A','G',('T','A','G')),'resonance':(None,None,())}
def members(z):return {n.split('/',1)[1]:n for n in z.namelist() if '/' in n and not n.endswith('/')}
def read(z,n):return z.read(members(z)[n])
def image(z,n,mode):return np.array(Image.open(io.BytesIO(read(z,n))).convert(mode))
def frames(a,w,h):
 assert a.shape[:2]==(h*4,w*8),a.shape
 return [a[i//8*h:(i//8+1)*h,i%8*w:(i%8+1)*w] for i in range(32)]
def encode(a):
 ok,b=cv2.imencode('.png',cv2.cvtColor(a,cv2.COLOR_RGB2BGR),[cv2.IMWRITE_PNG_COMPRESSION,3]);assert ok;return b.tobytes()
def piece_alphas(a,core=False):
 n,l,st,c=cv2.connectedComponentsWithStats((a>0).astype(np.uint8));parts={}
 for i in range(1,n):
  x,y=c[i];key='R3' if core else 'C' if 85<=x<=179 else ('S' if y<202 else 'I')+('I' if x<132 else 'D')
  if key not in parts:parts[key]=np.zeros_like(a)
  parts[key][l==i]=a[l==i]
 return parts

def project_alpha(a):
 m=np.zeros((LH,LW),np.uint8);x,y=OFF.astype(int);m[y:y+H,x:x+W]=a;return m

def occlusion(a):
 m=project_alpha(a);solid=(m>=128).astype(np.uint8)*255
 d=cv2.dilate(solid,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,GUARD))
 edge=cv2.GaussianBlur(d,(3,3),.65)
 return np.maximum.reduce([m,d,edge])

def roi_for(a):
 m=project_alpha(a);x,y,w,h=cv2.boundingRect((m>32).astype(np.uint8));pad=14
 x0=max(0,x-pad);y0=max(0,y-pad);x1=min(LW,x+w+pad);y1=min(LH,y+h+pad)
 support=cv2.dilate((m[y0:y1,x0:x1]>32).astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(17,17)))
 return x0,y0,x1,y1,support

def emitter(src,ref,colors,central=False):
 """Recover old local chromatic emission and reject native hull signal.
 Hue constraints and intensity caps follow the measured 1.0.7 emitter colors.
 """
 a=src.astype(np.float32);b=ref.astype(np.float32);different=np.clip((np.max(np.abs(a-b),axis=2)-1)/3,0,1)
 best=np.zeros(a.shape[:2],np.float32);out=np.zeros_like(a)
 for key in colors:
  c,cap=COLORS[key];c=np.array(c,np.float32);cap=155 if central else cap
  t=np.sum(a*c,axis=2)/np.sum(c*c);pred=t[:,:,None]*c
  err=np.max(np.abs(a-pred),axis=2);tol=2.0+.065*t
  confidence=np.clip((tol+1.5-err)/1.5,0,1)*np.clip((cap+8-t)/8,0,1)*different
  score=confidence*np.maximum(t,0);keep=score>best
  out[keep]=(np.minimum(t,cap)[:,:,None]*c*confidence[:,:,None])[keep];best[keep]=score[keep]
 return out

def load_poses(p):
 data=json.loads(p.read_text());return {k:np.array([f['matrix'] for f in z['frames']],np.float32) for k,z in data['zones'].items()}

def repair(light,old,ref_upper,ref_lower,ref_core,alpha,parts,poses,i,stem):
 fam=stem.removesuffix('-r3');upper,lower,central=FAMILIES[fam];mask=occlusion(alpha); ys,xs=np.where(mask>0)
 if not len(xs):return light.copy(),0,0
 x0,x1,y0,y1=int(xs.min()),int(xs.max())+1,int(ys.min()),int(ys.max())+1
 own=np.zeros((y1-y0,x1-x0,3),np.float32)
 for key,(x,y,xx,yy,support) in parts.items():
  cols=('R',) if key=='R3' else central if key=='C' else (upper,) if key.startswith('S') and upper else (lower,) if key.startswith('I') and lower else ()
  if not cols:continue
  ref=ref_core if key=='R3' else ref_upper if key.startswith('S') else ref_lower
  clean=emitter(old[y:yy,x:xx],ref[y:yy,x:xx],cols,key=='C')*support[:,:,None]
  # The 1.0.7 lights are pre-motion authored emissions; use exact 1.1.6 SE(2) poses.
  M=poses[key][i].copy();off=OFF-np.array([x,y],np.float32);M[:,2]+=off-M[:,:2]@off
  clean=cv2.warpAffine(clean,M,(xx-x,yy-y),flags=cv2.INTER_LINEAR)
  xa,xb,ya,yb=max(x,x0),min(xx,x1),max(y,y0),min(yy,y1)
  if xa<xb and ya<yb:
   own[ya-y0:yb-y0,xa-x0:xb-x0]=np.maximum(own[ya-y0:yb-y0,xa-x0:xb-x0],clean[ya-y:yb-y,xa-x:xb-x])
 m=mask[y0:y1,x0:x1].astype(np.float32)/255.;before=light[y0:y1,x0:x1]
 new=np.uint8(np.clip(before*(1-m[:,:,None])+own*m[:,:,None]+.5,0,255));out=light.copy();out[y0:y1,x0:x1]=new
 assert np.array_equal(new[m==0],before[m==0]);assert np.array_equal(new[m==1],np.uint8(np.clip(own[m==1]+.5,0,255)))
 return out,int(np.count_nonzero(np.any(new!=before,axis=2))),int(np.count_nonzero(m==1))

def main():
 ap=argparse.ArgumentParser(description=__doc__)
 for x in ('core','assets','r3','previous-assets','previous-r3','anchors','out'):ap.add_argument('--'+x,type=Path,required=True)
 ap.add_argument('--role',choices=['assets','r3','core','all'],default='all')
 a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True);poses=load_poses(a.anchors)
 zs=[zipfile.ZipFile(a.assets),zipfile.ZipFile(a.r3),zipfile.ZipFile(a.core)];prev=[zipfile.ZipFile(a.previous_assets),zipfile.ZipFile(a.previous_r3)];versions=['1.0.9','1.0.9','1.1.7'];roles=['assets','r3','core'];stats=[]
 for j,z in enumerate(zs):
  if a.role not in (roles[j],'all'):continue
  info=json.loads(read(z,'info.json'));oldver=info['version'];assert oldver==['1.0.8','1.0.8','1.1.6'][j];v=versions[j];info['version']=v
  if j==2:info['dependencies']=[x.replace('1.0.8','1.0.9') if 'experimental-thruster-engine-ering-assets' in x else x for x in info['dependencies']]
  name=info['name'];root=name+'_'+v;path=a.out/(root+'.zip');changed={}
  note='Restore per-frame hardware light occlusion after rigid-anchor animation; retain recovered local emission and unchanged exhaust.' if j<2 else 'Fix internal thruster light leaking through animated subsystems; update graphics dependencies.'
  changed['info.json']=(json.dumps(info,indent=2,ensure_ascii=False)+'\n').encode();changed['changelog.txt']=(f'---------------------------------------------------------------------------------------------------\nVersion: {v}\nDate: 2026-12-11\n  Bugfixes:\n    - {note}\n').encode()+read(z,'changelog.txt')
  if j<2:
   for part in (1,2):
    suffix=f'-light-{part}.png';ref_upper=frames(image(prev[0],DIR+'vulcanus'+suffix,'RGB'),LW,LH);ref_lower=frames(image(prev[0],DIR+'fulgora'+suffix,'RGB'),LW,LH)
    core_frames=frames(image(zs[0],DIR+f'resonance-r3-overlay-{part}.png','RGBA'),W,H) if j else None
    for rel in members(z):
     if not rel.endswith(suffix):continue
     stem=rel.split('/')[-1][:-len(suffix)];fam=stem.removesuffix('-r3')
     src=image(z,rel,'RGB');old=image(prev[j],rel,'RGB');lf=frames(src,LW,LH);of=frames(old,LW,LH)
     body=frames(image(z,DIR+stem+f'-overlay-{part}.png','RGBA'),W,H) if fam!='resonance' else None
     first=image(z,DIR+stem+'-overlay-1.png','RGBA')[:H,:W] if fam!='resonance' else None
     p=piece_alphas(first[:,:,3]) if first is not None else {}
     if j:
      core0=image(zs[0],DIR+'resonance-r3-overlay-1.png','RGBA')[:H,:W];p.update(piece_alphas(core0[:,:,3],True))
     parts={key:roi_for(alpha) for key,alpha in p.items() if np.any(alpha>32)}
     if j and fam!='resonance':ref_core=frames(image(prev[0],DIR+fam+suffix,'RGB'),LW,LH)
     else:ref_core=ref_lower
     count=covered=0;out=np.empty_like(src);target=frames(out,LW,LH)
     for k,f in enumerate(lf):
      i=(part-1)*32+k;alpha=body[k][:,:,3] if body is not None else np.zeros((H,W),np.uint8)
      if j:alpha=np.maximum(alpha,core_frames[k][:,:,3])
      target[k][:],delta,cov=repair(f,of[k],ref_upper[k],ref_lower[k],ref_core[k],alpha,parts,poses,i,stem);count+=delta;covered+=cov
      assert np.array_equal(target[k][420:],f[420:]),'Nozzle/exhaust region changed'
     changed[rel]=encode(out);stats.append({'sheet':rel,'changed_pixels':count,'fully_occluded_pixels':covered});print(j,stem,part,count,covered,flush=True)
  with zipfile.ZipFile(path,'w',zipfile.ZIP_DEFLATED,compresslevel=1) as out:
   for rel,n in members(z).items():out.writestr(root+'/'+rel,changed[rel] if rel in changed else z.read(n))
  with zipfile.ZipFile(path) as out:
   assert out.testzip() is None;assert len(members(out))==len(members(z));assert all(out.getinfo(members(out)[rel]).CRC==z.getinfo(n).CRC for rel,n in members(z).items() if rel not in changed)
   assert json.loads(read(out,'info.json'))['version']==v
  manifest={'role':roles[j],'name':name,'from':oldver,'to':v,'zip':path.name,'files':[{'path':r,'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b)} for r,b in sorted(changed.items())]}
  (a.out/(roles[j]+'-manifest.json')).write_text(json.dumps(manifest,indent=2)+'\n')
  (a.out/(roles[j]+'-validation.json')).write_text(json.dumps({'offset_px':OFF.tolist(),'guard':GUARD,'frames':len(stats)*32,'sheets':stats},indent=2)+'\n');stats=[]
  print('verified',path,path.stat().st_size,flush=True)
if __name__=='__main__':main()
