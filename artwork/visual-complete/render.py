"""Generate shared body overlays and paired additive light atlases. Requires pillow numpy opencv-python."""
from pathlib import Path
import argparse, os, multiprocessing as mp
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import cv2
from PIL import Image, ImageFilter
import build_preview as art
import emission
import resonant_exhaust
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/graphics/thruster-appearance/complete'
NAMES=dict(zip([*art.FAMILIES,'Resonance'],['vulcanus','fulgora','gleba','aquilo','afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery','resonance']))
W,H,LW,LH=art.W,art.H,art.LW,art.LH
OX,OY=art.OFFSET
COLORS={'Vulcanus':(255,99,54),'Fulgora':(231,89,201),'Gleba':(165,221,53),'Aquilo':(193,232,255),'Helios':(255,170,56),'Chimera':(199,201,77),'Janus':(82,157,255),'Zephyr':(71,214,106),'Aurora':(168,121,255),'Endurance':(55,226,214),'Resonance':(240,68,100)}
EDGES={'Janus':(255,130,45),'Zephyr':(164,93,224),'Aurora':(101,193,245),'Chimera':(185,101,39),'Helios':(235,90,25)}
STATE={}
def initialize(source,allow_reference):
 cv2.setNumThreads(1)
 if not allow_reference:
  for stem,w,h in [('thruster',W,H),('thruster-light',LW,LH)]:
   for j in (1,2):
    p=source/f'{stem}-{j}.png'
    with Image.open(p) as im:
     if im.size!=(8*w,4*h):raise ValueError(f'{p}: unexpected dimensions {im.size}')
 body=art.frames(source,'thruster',W,H,'RGBA'); lights=art.frames(source,'thruster-light',LW,LH,'RGB')
 ref=art.grey(body[0]);dis=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
 flows=[np.zeros((H,W,2),np.float32)]+[dis.calc(ref,art.grey(im),None) for im in body[1:]]
 master=art.make_masters()
 STATE.update(body=body,lights=lights,ref=ref,flows=flows,models=art.model_parts(master))
def base_light(light,family,frame=0,resonant=False):
 ar=np.array(light,dtype=np.float32); ar[:OY+345]*=.66
 if resonant: ar[:OY+345]*=np.array((1.,.88,.91),np.float32)
 region=ar[OY+345:]; lum=region.max(axis=2)/255
 y,x=np.indices(lum.shape,dtype=np.float32); u=(x-LW/2)/95; center=np.clip(1-abs(u),0,1); z=y/max(1,region.shape[0]-1);t=frame/64
 color=np.array(COLORS[family],np.float32);edge=np.array(EDGES.get(family,COLORS[family]),np.float32)
 mix=center.copy(); intensity=np.ones_like(lum)
 # Shape the existing light texture (not the simulation or long plume shader).
 if family=='Helios':
  mix=np.clip(1-abs(u)*1.4,0,1);intensity=.82+.17*np.cos(2*np.pi*(3*z-2*t))**2
 elif family=='Chimera':
  mix=np.clip(.5+.5*np.cos(2*np.pi*(z*2-t+u*.36)),0,1)*center;intensity=.8+.2*np.cos(2*np.pi*(z*2-t))**2
 elif family=='Janus':
  mix=np.clip((u+.42)/.84,0,1);intensity=.85+.15*np.cos(2*np.pi*(z-t+u*.3))**2
 elif family=='Zephyr':
  mix=np.exp(-((u-.10*np.sin(2*np.pi*(2*z-t)))/.44)**2);intensity=.72+.28*np.exp(-(u/.65)**2)
 elif family=='Aurora':
  mix=np.clip(1-abs(u)*1.15,0,1);intensity=.78+.22*np.cos(2*np.pi*(3*z-2*t))**2*center
 elif family=='Endurance':
  mix=np.exp(-(u/.66)**2);intensity=.87+.13*np.cos(2*np.pi*(z-t))**2
 hue=edge[None,None,:]*(1-mix[:,:,None])+color[None,None,:]*mix[:,:,None]
 hot=(lum**3*center*.58)[:,:,None]
 region[:]=(hue*(1-hot)+255*hot)*lum[:,:,None]*intensity[:,:,None]
 return np.clip(ar,0,255).astype(np.uint8)
def mask_light(native,overlay,items,flow,ref,frame,resonant,model=None):
 mask=np.asarray(overlay.getchannel('A').filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2)),np.float32)/255
 ar=native.copy(); roi=ar[OY:OY+H,OX:OX+W]; emissive=np.zeros((H,W,3),np.float32)
 for item in items:
  im,x,y,key=item;xx,yy=art.shift(item,flow,ref);h,w=im.height,im.width
  part=emission.component(im,key,frame,resonant)
  x0,y0=max(0,xx),max(0,yy);x1,y1=min(W,xx+w),min(H,yy+h)
  if x1>x0 and y1>y0:emissive[y0:y1,x0:x1]+=part[y0-yy:y1-yy,x0-xx:x1-xx]
 emissive=emissive*.85+cv2.GaussianBlur(emissive,(0,0),1.2)*.22
 roi[:]=np.clip(roi.astype(np.float32)*(1-mask[:,:,None])+emissive,0,255).astype(np.uint8)
 if resonant: ar=resonant_exhaust.nozzle_light(ar,not any(k!='resonance' for _,_,_,k in items),model)
 return Image.fromarray(ar,'RGB')
def generate(name):
 family=name.removesuffix(' R³');prom=name.endswith(' R³'); stem=NAMES[family]+('-r3' if prom else '')
 items=STATE['models'][name];ref=STATE['ref']
 for j in range(2):
  write_body=not prom or family=='Resonance'
  bsheet=Image.new('RGBA',(8*W,4*H)) if write_body else None
  lsheet=Image.new('RGB',(8*LW,4*LH))
  for i in range(32):
   n=j*32+i; ov,_=art.composite(items,STATE['flows'][n],ref)
   light=mask_light(base_light(STATE['lights'][n],family,n,prom),ov,items,STATE['flows'][n],ref,n,prom,NAMES[family])
   if write_body: bsheet.paste(ov,(i%8*W,i//8*H))
   lsheet.paste(light,(i%8*LW,i//8*LH))
  for im,typ in [(bsheet,'overlay'),(lsheet,'light')]:
   if im is None: continue
   p=OUT/f'{stem}-{typ}-{j+1}.png';tmp=p.with_suffix('.tmp');im.save(tmp,format='PNG',compress_level=5);tmp.replace(p)
 print('Generated',name,flush=True)
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('--reference-webp',action='store_true');p.add_argument('--jobs',type=int,default=2);p.add_argument('--only',nargs='+',help='Render only the named configurations (quote names with spaces)');args=p.parse_args();OUT.mkdir(parents=True,exist_ok=True)
 resonant_exhaust.write_lookups(OUT.parent)
 names=list(art.FAMILIES)+[k+' R³' for k in art.FAMILIES]+['Resonance R³']
 if args.only:
  if not set(args.only)<=set(names):p.error('Unknown configuration in --only')
  names=args.only
 if args.jobs<=1:
  initialize(args.source,args.reference_webp)
  for name in names:generate(name)
 elif os.name!='nt':
  initialize(args.source,args.reference_webp)
  with ProcessPoolExecutor(max_workers=args.jobs,mp_context=mp.get_context('fork')) as e:list(e.map(generate,names))
 else:
  with ProcessPoolExecutor(max_workers=args.jobs,initializer=initialize,initargs=(args.source,args.reference_webp)) as e:list(e.map(generate,names))
if __name__=='__main__':main()
