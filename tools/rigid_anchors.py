#!/usr/bin/env python3
"""Offline rigid-anchor sprite generator. Requires numpy, opencv-python, Pillow."""
import argparse,io,json,zipfile,hashlib
from pathlib import Path
import cv2,numpy as np
from PIL import Image
cv2.setNumThreads(1)
W,H=264,542; LW,LH=384,832; OFF=np.array([60.,48.]); DIR='graphics/thruster-appearance/complete/'
POINTS={'SI':[(32,94),(76,87),(43,160)],'SD':[(199,104),(225,145),(214,172)],'II':[(49,220),(65,289),(19,289)],'ID':[(193,289),(228,298),(181,270)],'C':[(105,310),(145,310),(130,319)],'R3':[(86,46),(168,46),(119,133),(165,145)]}
def files(z):return {n.split('/',1)[1]:n for n in z.namelist() if '/' in n and not n.endswith('/')}
def read(z,n):return z.read(files(z)[n])
def image(z,n,mode):return np.array(Image.open(io.BytesIO(read(z,n))).convert(mode))
def frames(a,w,h):return [a[i//8*h:(i//8+1)*h,i%8*w:(i%8+1)*w] for i in range(32)]
def encode(fs):
 h,w=fs[0].shape[:2];a=np.zeros((h*4,w*8,fs[0].shape[2]),np.uint8)
 for i,f in enumerate(fs):a[i//8*h:(i//8+1)*h,i%8*w:(i%8+1)*w]=f
 b=io.BytesIO();Image.fromarray(a).save(b,format='PNG',compress_level=3);return b.getvalue()
def rot(a):return np.array([[np.cos(a),-np.sin(a)],[np.sin(a),np.cos(a)]])
def fit(p,q,w):
 w=w/w.sum();pc=(p*w[:,None]).sum(0);qc=(q*w[:,None]).sum(0);a=p-pc;b=q-qc
 ang=np.arctan2(np.sum(w*(a[:,0]*b[:,1]-a[:,1]*b[:,0])),np.sum(w*np.sum(a*b,axis=1)));return ang,qc-rot(ang)@pc
def match(f,ref,x,y):
 h=s=7;t=ref[y-h:y+h+1,x-h:x+h+1];v=f[y-h-s:y+h+s+1,x-h-s:x+h+s+1];r=cv2.matchTemplate(v,t,cv2.TM_CCOEFF_NORMED);_,score,_,(u,v)=cv2.minMaxLoc(r);sub=[]
 for arr,j in [(r[v,:],u),(r[:,u],v)]:
  delta=0.
  if 0<j<len(arr)-1:
   a,b,c=arr[j-1:j+2];den=a-2*b+c
   if abs(den)>1e-8:delta=float(np.clip(.5*(a-c)/den,-.5,.5))
  sub.append(delta)
 return [x+u-s+sub[0],y+v-s+sub[1]],score
def track(path):
 fs=[]
 with zipfile.ZipFile(path) as z:
  for n in ['thruster-1.png','thruster-2.png']:
   a=np.array(Image.open(io.BytesIO(z.read(n))).convert('RGBA'));assert a.shape==(H*4,W*8,4)
   for f in frames(a,W,H):
    g=cv2.cvtColor(f[:,:,:3],cv2.COLOR_RGB2GRAY);g[f[:,:,3]<100]=0;fs.append(g)
 poses={};report={}
 for key,points in POINTS.items():
  p=np.array(points,float);center=p.mean(0);raw=[];obs=[]
  for f in fs:
   q,s=zip(*(match(f,fs[0],x,y) for x,y in points));q=np.array(q);s=np.array(s);w=np.where(s>=.65,np.maximum(s,0)**3,0.)
   if np.count_nonzero(w)>=2:
    ang,t=fit(p,q,w);err=np.linalg.norm(p@rot(ang).T+t-q,axis=1)
    if np.count_nonzero(w)>=3 and err[w>0].max()>1.5:
     w[np.argmax(np.where(w>0,err,-1))]=0;ang,t=fit(p,q,w)
   elif np.any(w):ang=0.;t=q[w>0][0]-p[w>0][0]
   else:ang=0.;t=np.zeros(2)
   raw.append([ang,*(rot(ang)@center+t-center)]);obs.append((q,s,w))
  raw=np.array(raw);smooth=.125*np.roll(raw,1,axis=0)+.75*raw+.125*np.roll(raw,-1,axis=0);smooth-=smooth[0].copy();ms=[];rec=[];errors=[]
  for i,(ang,dx,dy) in enumerate(smooth):
   R=rot(ang);t=center+np.array([dx,dy])-R@center;M=np.c_[R,t];ms.append(M);assert np.allclose(R.T@R,np.eye(2)) and np.isclose(np.linalg.det(R),1)
   q,s,w=obs[i];err=np.linalg.norm(p@R.T+t-q,axis=1);rms=float(np.sqrt(np.mean(err[w>0]**2))) if np.any(w) else None
   if rms is not None:errors.append(rms)
   rec.append(dict(frame=i+1,angle_deg=float(np.degrees(ang)),matrix=M.tolist(),observed=q.tolist(),confidence=s.tolist(),used=(w>0).tolist(),rms_px=rms))
  poses[key]=np.array(ms);report[key]=dict(anchors=points,pivot=center.tolist(),frames=rec,p95_residual_px=float(np.percentile(errors,95)),angle_range_deg=np.degrees([smooth[:,0].min(),smooth[:,0].max()]).tolist());print(key,report[key]['p95_residual_px'],report[key]['angle_range_deg'],flush=True)
 return poses,report
def pieces(a,core=False):
 n,l,stats,c=cv2.connectedComponentsWithStats((a[:,:,3]>0).astype(np.uint8));parts={}
 for i in range(1,n):
  x,y=c[i];key='R3' if core else 'C' if 85<=x<=179 else ('S' if y<202 else 'I')+('I' if x<132 else 'D')
  if key not in parts:parts[key]=np.zeros_like(a)
  parts[key][l==i]=a[l==i]
 assert np.array_equal(np.maximum.reduce([p[:,:,3] for p in parts.values()]),a[:,:,3]);return parts
def warp(a,M):
 v=a.astype(np.float32)/255;v[:,:,:3]*=v[:,:,3:4];v=cv2.warpAffine(v,M,(W,H),flags=cv2.INTER_LINEAR);v[:,:,:3]/=np.maximum(v[:,:,3:4],1e-8);v=np.uint8(np.clip(v*255+.5,0,255));v[v[:,:,3]==0]=0;return v
def render(parts,poses,i):
 im=Image.new('RGBA',(W,H))
 for key,a in parts.items():im.alpha_composite(Image.fromarray(warp(a,poses[key][i])))
 return np.array(im)
def support(a,b):
 m=np.zeros((LH,LW),np.float32);x,y=OFF.astype(int);m[y:y+H,x:x+W]=np.maximum(a[:,:,3],b[:,:,3])/255.;return cv2.GaussianBlur(cv2.dilate(m,np.ones((7,7),np.uint8)),(5,5),.9)
def light(src,refs,supports,poses,i):
 # Flattened lights: move signed local contribution against a family with no module at this mount.
 # Only a cropped region is processed; the rest of the original light remains byte-identical.
 out=src.astype(np.float32);base=out.copy()
 for key,(x,y,w,h,mask) in supports.items():
  M=poses[key][i].copy();off=OFF-np.array([x,y]);M[:,2]+=off-M[:,:2]@off
  bg=refs[key][y:y+h,x:x+w].astype(np.float32);delta=(base[y:y+h,x:x+w]-bg)*mask[:,:,None]
  out[y:y+h,x:x+w]+=cv2.warpAffine(delta,M,(w,h),flags=cv2.INTER_LINEAR)-delta
 return np.uint8(np.clip(out+.5,0,255))
def main():
 ap=argparse.ArgumentParser()
 for n in ['atlas','core','assets','r3','legacy-assets','legacy-r3','out']:ap.add_argument('--'+n,type=Path,required=True)
 a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True);zs=[zipfile.ZipFile(p) for p in [a.assets,a.r3,a.core]];legacy=[zipfile.ZipFile(p) for p in [a.legacy_assets,a.legacy_r3]]
 poses,metrics=track(a.atlas);report=dict(schema=1,frame_size=[W,H],light_frame_size=[LW,LH],light_offset_px=OFF.tolist(),source_atlas_sha256=hashlib.sha256(a.atlas.read_bytes()).hexdigest(),zones=metrics)
 (a.out/'rigid-anchors.json').write_text(json.dumps(report,indent=2)+'\n');changed=[{},{},{}];pmap=[{},{}];oldmap=[{},{}]
 for j in range(2):
  for rel in files(zs[j]):
   if not rel.endswith('-overlay-1.png'):continue
   stem=rel.split('/')[-1][:-len('-overlay-1.png')];f=image(zs[j],rel,'RGBA')[:H,:W].copy();p=pieces(f,stem=='resonance-r3');pmap[j][stem]=p
   try:oldmap[j][stem]=pieces(image(legacy[j],rel,'RGBA')[:H,:W].copy(),stem=='resonance-r3')
   except KeyError:oldmap[j][stem]=p
   for part in (1,2):
    fs=[f.copy() if i==0 else render(p,poses,i) for i in range((part-1)*32,part*32)];changed[j][DIR+stem+f'-overlay-{part}.png']=encode(fs)
   print('body',stem,list(p),flush=True)
 for part in (1,2):
  def get(j,stem):return frames(image(zs[j],DIR+stem+f'-light-{part}.png','RGB'),LW,LH)
  upper=get(0,'gleba');lower=get(0,'fulgora');bare=get(1,'resonance-r3')
  for j in range(2):
   for rel in files(zs[j]):
    if not rel.endswith(f'-light-{part}.png'):continue
    stem=rel.split('/')[-1][:-len(f'-light-{part}.png')];p=dict(pmap[j].get(stem,{}));old=dict(oldmap[j].get(stem,{}))
    if j:p.update(pmap[0]['resonance-r3']);old.update(oldmap[0]['resonance-r3'])
    masks={}
    for key,v in p.items():
     m=support(v,old.get(key,v));x,y,w,h=cv2.boundingRect((m>0).astype(np.uint8));x0=max(0,x-8);y0=max(0,y-8);x1=min(LW,x+w+8);y1=min(LH,y+h+8);masks[key]=(x0,y0,x1-x0,y1-y0,m[y0:y1,x0:x1])
    corebg=get(0,stem.removesuffix('-r3')) if j and stem!='resonance-r3' else lower
    src=frames(image(zs[j],rel,'RGB'),LW,LH);new=[]
    for k,f in enumerate(src):
     i=(part-1)*32+k;refs={key:corebg[k] if key=='R3' else bare[k] if j else upper[k] if key.startswith('S') else lower[k] for key in p}
     new.append(f.copy() if i==0 else light(f,refs,masks,poses,i))
    changed[j][rel]=encode(new);print('light',stem,part,flush=True)
 versions=['1.0.8','1.0.8','1.1.6']
 for j,z in enumerate(zs):
  v=versions[j];info=json.loads(read(z,'info.json'));info['version']=v
  if j==2:info['dependencies']=[x.replace('1.0.7','1.0.8') if 'experimental-thruster-engine-ering-assets' in x else x for x in info['dependencies']]
  changed[j]['info.json']=(json.dumps(info,indent=2,ensure_ascii=False)+'\n').encode();note='Rigid 2D transforms from 19 native mounting anchors; synchronize local light contributions without deforming hardware.' if j<2 else 'Update graphics dependencies for rigid anchor animation; no gameplay changes.'
  changed[j]['changelog.txt']=(f'---------------------------------------------------------------------------------------------------\nVersion: {v}\nDate: 2026-12-11\n  Changes:\n    - {note}\n').encode()+read(z,'changelog.txt');root=info['name']+'_'+v;path=a.out/(root+'.zip')
  with zipfile.ZipFile(path,'w',zipfile.ZIP_DEFLATED,compresslevel=1) as out:
   for rel,n in files(z).items():out.writestr(root+'/'+rel,changed[j][rel] if rel in changed[j] else z.read(n))
  with zipfile.ZipFile(path) as out:
   assert out.testzip() is None;assert len(files(out))==len(files(z))
   for rel in files(z):
    if rel not in changed[j]:assert out.getinfo(files(out)[rel]).CRC==z.getinfo(files(z)[rel]).CRC
  print('verified',path,path.stat().st_size,flush=True)
 with zipfile.ZipFile(a.out/'ETE_1.1.6_incremental.zip','w',zipfile.ZIP_DEFLATED,compresslevel=1) as out:
  for j,z in enumerate(zs):
   name=json.loads(read(z,'info.json'))['name']
   for rel,data in changed[j].items():out.writestr(name+'/'+rel,data)
  out.write(__file__,'tools/rigid_anchors.py');out.write(a.out/'rigid-anchors.json','tools/rigid-anchors.json');out.writestr('tools/requirements-rigid-anchors.txt','numpy\nopencv-python\nPillow\n')
  out.writestr('README-incremental.md','''# ETE 1.1.6 incremental (from Core 1.1.5 / Assets 1.0.7)\n\nCopy changed files into corresponding mod roots (unversioned names). No deletions. No Lua changes. Tools are offline development only.\n\nRebuild: `python tools/rigid_anchors.py --atlas thruster-atlas.zip --core experimental-thruster-engine-ering_1.1.5.zip --assets experimental-thruster-engine-ering-assets_1.0.7.zip --r3 experimental-thruster-engine-ering-assets-r3_1.0.7.zip --legacy-assets experimental-thruster-engine-ering-assets_1.0.2.zip --legacy-r3 experimental-thruster-engine-ering-assets-r3_1.0.2.zip --out build`\n\nBody modules use SE(2) matrices, with cyclic temporal smoothing. Light contributions are estimated from flattened RGB atlases using legacy envelopes and bare-at-mount references; native light atlas unavailable. Registration estimated at (60,48) pixels. Hull reflection atlases, exhaust and unrelated graphics unchanged. In-game verification pending.\n''')
 with zipfile.ZipFile(a.out/'ETE_1.1.6_incremental.zip') as z:assert z.testzip() is None
 print('incremental verified',flush=True)
if __name__=='__main__':main()
