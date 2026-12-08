"""Validate emission shape/phase and R3 effect without requiring the game."""
from pathlib import Path
import sys
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'artwork/visual-complete'))
import build_preview as art
import emission
master=art.make_masters()
models=art.model_parts(master)
keys=('afterburner','chimera','janus','zephyr','aurora','endurance')
for key in keys+('resonance',):
 im=art.sized(master[key],78,88) if key!='resonance' else art.sized(master[key],92,166)
 frames=[emission.component(im,key,i) for i in range(64)]
 assert np.allclose(frames[0],emission.component(im,key,64),atol=.001),key
 assert any(np.max(np.abs(f-frames[0]))>5 for f in frames[1:]),key
 assert not np.any(frames[0][np.asarray(im.getchannel('A'))==0]),key
 if key in keys:
  assert any(np.max(np.abs(f-emission.component(im,key,i,True)))>1 for i,f in enumerate(frames)),key
 print('PASS: independent emission mask, cycle, alpha and resonant impulse:',key)
# Exact same mounted compact upper reactor in each of the 11 resonant variants.
ref=models['Resonance R³']
for family in art.FAMILIES:
 assert len(ref)==1 and len(models[family+' R³'])==len(models[family])+1
 for p,q in zip(models[family+' R³'][-1:],ref):
  assert p[1:]==q[1:] and p[0].tobytes()==q[0].tobytes()
print('PASS: one processed-material reactor across 11 R3 variants')

# New mounting envelopes (source-frame pixels). The entire tracked synergy remains above nozzle fins.
import json
anchors=json.loads((ROOT/'artwork/visual-complete/anchors.json').read_text())
report=json.loads((ROOT/'artwork/visual-complete/overlap-report.json').read_text())
for name,items in anchors.items():
 assert all(i['asset']!='resonance-coupling' for i in items)
 for i in items:
  if i['asset']=='resonance': assert i['y']>=15 and i['y']+i['height']<=195 and i['height']>=150
  if i['asset'] in keys: assert i['y']>=244 and i['y']+i['height']<=332
 assert report[name]['maximum_overlap_pixels']==0 and report[name]['clipped_parts']==0
 for k,b in report[name]['tracked_bounds'].items():
  if k in keys: assert b[1]>=235 and b[3]<=337
  if k=='resonance': assert b[1]>=10 and b[3]<=200
print('PASS: new upper and central mounting envelopes, no overlap or clipping across reference frames')

# Verify all shader colour lookup textures, preserving black and original dimensions.
from PIL import Image
import resonant_exhaust as exhaust
flames=ROOT/'assets/graphics/thruster-appearance'
for p in sorted(flames.glob('*-flame.png')):
 if p.name.endswith('-r3-flame.png'): continue
 old=np.asarray(Image.open(p));new=np.asarray(Image.open(p.with_name(p.name.replace('-flame.png','-r3-flame.png'))))
 assert old.shape==new.shape==(832,384,3)
 assert np.array_equal(new,exhaust.flame_lookup(old,p.name=='resonance-flame.png',p.name.removesuffix('-flame.png')))
 assert np.all(new[old.max(axis=2)==0]==0)
 assert np.all(new[:,:,0]>=old[:,:,0])
 assert np.any(new!=old)
 delta=np.abs(new.astype(float)-old.astype(float))
 assert np.max(delta)<145
 # A pale region of the lookup must no longer receive only a barely visible accent.
 peak=old.max(axis=2);chroma=(peak.astype(float)-old.min(axis=2))/np.maximum(peak,1)
 pale=(peak>160)&(chroma<0.25)
 assert np.any(pale)
 assert np.mean(delta[:,:,1][pale])>45*exhaust.strength(p.name.removesuffix('-flame.png')), p.name
print('PASS: eleven R3-only flame lookup textures; same dimensions, black retained, stronger crimson mix with measurable pale-band contrast')
sample=np.zeros((832,384,3),np.uint8);sample[:]=[82,157,255]
nozzle=exhaust.nozzle_light(sample)
assert np.array_equal(nozzle[:exhaust.START_Y],sample[:exhaust.START_Y])
assert nozzle[450,192,0]>sample[450,192,0] and nozzle[-1,192,0]>sample[-1,192,0]
assert nozzle[450,192,0]>nozzle[-1,192,0]
print('PASS: nozzle accent below hardware; stronger at throat, fades into trail')
