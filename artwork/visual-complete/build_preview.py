"""Static art review, not a Factorio release. Requires Pillow, numpy, opencv-python.
Pass the native thruster sprite directory (or the provided reduced WebP reference directory).
"""
from pathlib import Path
import argparse, json, math
import numpy as np
import cv2
from PIL import Image, ImageOps, ImageDraw, ImageFont, ImageFilter, ImageChops
HERE=Path(__file__).resolve().parent
A=HERE/'assets'; OUT=HERE/'renders'; OUT.mkdir(exist_ok=True)
W,H=264,542; LW,LH=384,832; OFFSET=(63,67)
R=Image.Resampling.LANCZOS
R3_BODY_TINT=(1.0,0.82,0.86)

def resonant_body(im):
 ar=np.array(im,dtype=np.uint8).copy()
 ar[:,:,:3]=np.round(ar[:,:,:3]*np.array(R3_BODY_TINT)).astype(np.uint8)
 return Image.fromarray(ar,'RGBA')
FAMILIES={
 'Vulcanus':('vulcanus',None,None), 'Fulgora':(None,'fulgora',None),
 'Gleba':('gleba',None,None), 'Aquilo':(None,'aquilo',None),
 'Helios':('vulcanus','fulgora','afterburner'), 'Chimera':('vulcanus','gleba','chimera'),
 'Janus':('vulcanus','aquilo','janus'), 'Zephyr':('gleba','fulgora','zephyr'),
 'Aurora':('aquilo','fulgora','aurora'), 'Endurance':('gleba','aquilo','endurance')}
# Palette for the visualisation only, not a change to the prototype.
COLORS={'Vulcanus':(255,118,50),'Fulgora':(220,100,255),'Gleba':(162,226,75),'Aquilo':(133,205,255),'Helios':(255,181,45),'Chimera':(216,218,76),'Janus':(120,186,255),'Zephyr':(89,216,139),'Aurora':(111,157,255),'Endurance':(74,222,204),'Resonance':(255,69,125)}
COMP_COL={'vulcanus':(241,166,83),'fulgora':(188,135,229),'gleba':(149,194,88),'aquilo':(137,196,228),'resonance':(224,94,123),'empty':(93,117,129)}

def read(name): return Image.open(A/f'{name}.png').convert('RGBA')
def trim(im):
 return im.crop(im.getbbox())
def matte(im):
 im=im.copy(); a=np.asarray(im.getchannel('A')).astype(float); a=np.clip((a-85)/(248-85),0,1)*255; im.putalpha(Image.fromarray(a.astype('uint8')));return trim(im)
def fit(im,w,h):
 im=trim(im); im.thumbnail((w,h),R) if im.width>=w or im.height>=h else None
 return im

def sized(im,w,h,ang=0,mirror=False):
 im=trim(im)
 if mirror: im=ImageOps.mirror(im)
 if ang: im=im.rotate(ang,resample=Image.Resampling.BICUBIC,expand=True)
 im=trim(im); s=min(w/im.width,h/im.height);return im.resize((max(1,round(im.width*s)),max(1,round(im.height*s))),R)
def darken(im,f=.83):
 a=im.getchannel('A'); c=np.array(im.convert('RGB')).astype(float)*f; im=Image.fromarray(np.uint8(np.clip(c,0,255))).convert('RGBA');im.putalpha(a);return im

def paste_center(canvas,im,x,y): canvas.alpha_composite(im,(round(x-im.width/2),round(y-im.height/2)))
def crop_fraction(im,box):
 w,h=im.size;return trim(im.crop(tuple(round(a*b) for a,b in zip(box,(w,h,w,h)))))

def make_masters():
 # Seven independent rendered assemblies, not composites of planetary PNGs.
 masters={k:read(k+'-master') for k in ('afterburner','chimera','janus','zephyr','aurora','endurance')}
 masters.update({k:read(k+'-clean') for k in ('gleba','aquilo','resonance')})
 return masters

def pilot_parts(name):
 im=read(f'{name}-module'); regs={'vulcanus':[(0,190,115,321),(149,190,264,321)],'fulgora':[(0,65,112,205),(151,65,264,211)],'afterburner':[(24,311,240,433)]}[name]; out=[]
 for box in regs:
  c=im.crop(box);b=c.getbbox();out.append((darken(c.crop(b)),box[0]+b[0],box[1]+b[1],name))
 return out

def pos(im,cx,cy,w,h,key,ang=0,mirror=False):
 im=darken(sized(im,w,h,ang,mirror));return (im,round(cx-im.width/2),round(cy-im.height/2),key)

def model_parts(master):
 out={}; base={k:pilot_parts(k) for k in ('vulcanus','fulgora','afterburner')}
 for family,(middle,upper,syn) in FAMILIES.items():
  pieces=[]
  for k,cy in [(middle,262),(upper,137)]:
   if not k: continue
   if k in base: pieces.extend(base[k]);continue
   # Narrow master modules, separate left/right mounts, no crossing centre.
   pieces.extend([pos(master[k],46,cy,53,98,k,4),pos(master[k],218,cy,53,98,k,-4,True)])
  if syn:
   pieces.append(pos(master[syn],132,288,78,88,syn))
  out[family]=pieces
 core=[pos(master['resonance'],132,103,92,166,'resonance')]
 out['Resonance R³']=core[:]
 for k in FAMILIES:out[k+' R³']=out[k]+core
 return out

def frames(source,stem,w,h,mode):
 ims=[]
 for j in (1,2):
  p=source/f'{stem}-{j}.png'
  if not p.exists():p=source/f'{stem}-{j}(1).webp'
  im=Image.open(p).convert(mode);sw,sh=im.size
  for i in range(32):
   x,y=i%8,i//8;ims.append(im.crop((round(x*sw/8),round(y*sh/4),round((x+1)*sw/8),round((y+1)*sh/4))).resize((w,h),R))
 return ims

def grey(im):
 ar=np.asarray(im).astype(np.float32);return cv2.cvtColor((ar[:,:,:3]*ar[:,:,3:4]/255).astype('uint8'),cv2.COLOR_RGB2GRAY)
def shift(item,flow,ref):
 im,x,y,k=item;f=flow[y:y+im.height,x:x+im.width];valid=ref[y:y+im.height,x:x+im.width]>18
 d=np.clip(np.median(f[valid],axis=0),-16,16) if valid.any() else (0,0)
 return (x+round(float(d[0])),y+round(float(d[1])))
def composite(items,flow,ref,shadow=True):
 overlay=Image.new('RGBA',(W,H)); layers=[]
 for item in items:
  im,x,y,k=item; xx,yy=shift(item,flow,ref); layer=Image.new('RGBA',(W,H));layer.alpha_composite(im,(xx,yy)); layers.append((k,layer));overlay.alpha_composite(layer)
 return overlay,layers

def active(base,overlay,light,color,family,resonant=False,items=None,flow=None,ref=None,frame=0):
 from render import base_light, mask_light
 lit=mask_light(base_light(light,family,frame,resonant),overlay,items,flow,ref,frame,resonant)
 im=Image.new('RGB',(LW,LH),(15,19,23));im.paste(base,OFFSET,base)
 return ImageChops.add(im,lit)

def font(n,bold=False):
 p='/usr/share/fonts/truetype/dejavu/DejaVuSans'+('-Bold' if bold else '')+'.ttf'
 for candidate in (p,'DejaVuSans-Bold.ttf' if bold else 'DejaVuSans.ttf','arialbd.ttf' if bold else 'arial.ttf'):
  try:return ImageFont.truetype(candidate,n)
  except OSError:pass
 return ImageFont.load_default(size=n)
def text_center(d,txt,x,y,f,fill): d.text((x,y),txt,font=f,fill=fill,anchor='mt')
def contact(renders,active_mode=False):
 # Pair standard and R3 side by side for direct comparison, full-resolution artwork.
 cw,ch=568,(730 if active_mode else 606); width=5*cw+40; height=2*ch+400+100
 canvas=Image.new('RGB',(width,height),(19,24,28)); d=ImageDraw.Draw(canvas)
 d.text((30,18),'ETE 0.9.8  /  '+('ENCENDIDOS' if active_mode else 'APAGADOS'),font=font(30,True),fill=(227,232,234));d.text((30,57),'Composición sobre sprites reales · previsualización, no captura del juego',font=font(18),fill=(155,169,177))
 for i,k in enumerate(FAMILIES):
  x=20+(i%5)*cw;y=100+(i//5)*ch; d.rounded_rectangle((x+4,y,x+cw-8,y+ch-12),radius=12,fill=(26,31,35),outline=(57,68,74),width=2)
  text_center(d,k,x+cw/2,y+12,font(23,True),COLORS[k]);
  for j,name in enumerate((k,k+' R³')):
   im=renders[name]; target=(264,570) if active_mode else (254,523); im=im.copy();im.thumbnail(target,R); xp=x+cw//4+j*cw//2;yp=y+56
   if im.mode=='RGBA':canvas.paste(im,(xp-im.width//2,yp),im)
   else:canvas.paste(im,(xp-im.width//2,yp))
   text_center(d,'STANDARD' if j==0 else 'R³',xp,y+ch-42,font(18,True),(174,184,190) if j==0 else (232,132,161))
 # Pure resonance, same processed-material reactor, shown at same scale proportionally in available area.
 name='Resonance R³';im=renders[name].copy();im.thumbnail((175,340),R);x=width//2;y=100+2*ch+7
 text_center(d,name,x,y,font(22,True),COLORS['Resonance']);
 canvas.paste(im,(x-im.width//2,y+32),im if im.mode=='RGBA' else None)
 return canvas

def schematic(renders):
 w,h=226,296; grid=Image.new('RGBA',(w,h),(30,43,50,255)); d=ImageDraw.Draw(grid)
 for x in range(0,w,10):d.line((x,0,x,h),fill=(39,54,61,255))
 for y in range(0,h,10):d.line((0,y,w,y),fill=(39,54,61,255))
 for x in range(0,w,50):d.line((x,0,x,h),fill=(53,70,78,255))
 for y in range(0,h,50):d.line((0,y,w,y),fill=(53,70,78,255))
 out=Image.new('RGBA',(7*w,6*h)); planets=['empty','vulcanus','fulgora','gleba','aquilo']
 lookup={frozenset(x for x in pair[:2] if x):k for k,pair in FAMILIES.items()};rows=[]
 for first in planets:
  for second in planets:
   if first!='empty' and first==second:continue
   for on in (False,True):
    pset=frozenset(v for v in (first,second) if v!='empty');family=lookup.get(pset,'Vanilla'); key=family+' R³' if on and family!='Vanilla' else ('Resonance R³' if on else family)
    cell=grid.copy();d=ImageDraw.Draw(cell); body=renders[key].copy();body.thumbnail((142,276),R); bx=(w-body.width)//2;by=(h-body.height)//2
    # Draw external connector routes to the actual position of each subsystem.
    cell.alpha_composite(body,(bx,by));d=ImageDraw.Draw(cell)
    mapping=FAMILIES.get(family,(None,None,None)); scale=body.height/H
    for slot,(component,y) in enumerate(((first,72),(second,224))):
     col=COMP_COL[component]; lane=22+slot*8
     target_y=round(by+scale*(137 if component==mapping[1] else 262)) if component!='empty' else (91 if slot==0 else 205)
     target_x=round(bx+scale*32) if component!='empty' else 53
     d.line([(0,y),(lane,y),(lane,target_y),(target_x,target_y)],fill=col,width=2)
     d.ellipse((target_x-3,target_y-3,target_x+3,target_y+3),outline=col,width=1)
    col=COMP_COL['resonance' if on else 'empty'];target_y=round(by+scale*103) if on else 148;target_x=round(bx+scale*170) if on else 172
    d.line([(225,148),(198,148),(198,target_y),(target_x,target_y)],fill=col,width=2)
    d.ellipse((target_x-3,target_y-3,target_x+3,target_y+3),outline=col,width=1)
    out.paste(cell,((len(rows)%7)*w,(len(rows)//7)*h));rows.append((first,second,on,key))
 return out,rows

def main():
 ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);args=ap.parse_args();cv2.setNumThreads(2)
 master=make_masters();models=model_parts(master);body=frames(args.source,'thruster',W,H,'RGBA');light=frames(args.source,'thruster-light',LW,LH,'RGB')[0];ref=grey(body[0]);dis=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM);flows=[np.zeros((H,W,2),np.float32)]+[dis.calc(ref,grey(im),None) for im in body[1:]]
 idle={'Vanilla':body[0]};act={};report={};manifest={}
 for name,items in models.items():
  ov,layers=composite(items,flows[0],ref); im=resonant_body(body[0]) if name.endswith(' R³') else body[0].copy();im.alpha_composite(ov);idle[name]=im
  family=name.removesuffix(' R³');act[name]=active(im,ov,light,COLORS[family],family,name.endswith(' R³'),items,flows[0],ref,0)
  manifest[name]=[{'asset':k,'x':x,'y':y,'width':im.width,'height':im.height} for im,x,y,k in items]
  # check actual occupied pixels across all 64 frames, not just bounding boxes.
  max_overlap=0;bad_frames=0; pairs={};clipped=0; tracked={}
  for flow in flows:
   masks=[]
   for item in items:
    im,x,y,k=item; xx,yy=shift(item,flow,ref);clipped+=int(xx<0 or yy<0 or xx+im.width>W or yy+im.height>H)
    b=tracked.setdefault(k,[xx,yy,xx+im.width,yy+im.height]);b[:]=[min(b[0],xx),min(b[1],yy),max(b[2],xx+im.width),max(b[3],yy+im.height)]
    layer=Image.new('L',(W,H));layer.paste(im.getchannel('A'),(xx,yy));masks.append((k,np.asarray(layer)>=128))
   overlap=0
   for i,(k,m) in enumerate(masks):
    for l,n in masks[i+1:]:
     count=int(np.count_nonzero(m&n));overlap+=count
     if count:pairs[k+' / '+l]=max(pairs.get(k+' / '+l,0),count)
   max_overlap=max(max_overlap,overlap);bad_frames+=bool(overlap)
  report[name]={'maximum_overlap_pixels':max_overlap,'frames_with_overlap':bad_frames,'pairs':pairs,'clipped_parts':clipped,'tracked_bounds':tracked}
  idle[name].save(OUT/(name.replace(' ','-').replace('³','3')+'-idle.png'))
  act[name].save(OUT/(name.replace(' ','-').replace('³','3')+'-active.png'))
  print(name,report[name],flush=True)
 contact(idle).save(HERE/'ETE-0.9.8-apagados.png');contact(act,True).save(HERE/'ETE-0.9.8-encendidos.png')
 sheet,rows=schematic(idle);sheet.save(HERE/'ETE-0.9.8-banco-atlas.png')
 (HERE/'anchors.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False));(HERE/'overlap-report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False));(HERE/'schematic-index.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False))
if __name__=='__main__':main()
