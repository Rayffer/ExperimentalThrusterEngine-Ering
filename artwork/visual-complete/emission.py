"""Authored emission windows on independent hardware. Coordinates are normalized against each cropped master, not inferred from pixel saturation."""
import math
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
# shape, normalized rectangle, RGB, phase, baseline, amplitude, sharpness
def e(box,color,phase=0,base=.12,amp=.58,sharp=3):return ('ellipse',box,color,phase,base,amp,sharp)
def r(box,color,phase=0,base=.12,amp=.58,sharp=3):return ('rect',box,color,phase,base,amp,sharp)
HOT=(255,151,46); GOLD=(255,214,99); BIO=(171,245,65); ICE=(116,224,255); VIO=(181,115,255); TEAL=(85,244,218); RED=(255,64,100)
REGIONS={
 'afterburner':[e((.16,.52,.27,.68),HOT,0),e((.25,.45,.36,.63),GOLD,.14),e((.35,.42,.43,.58),GOLD,.28),e((.57,.42,.65,.58),GOLD,.28),e((.64,.45,.75,.63),GOLD,.14),e((.73,.52,.84,.68),HOT,0)],
 'chimera':[e((.12,.36,.35,.72),BIO,0,.13,.5),e((.38,.26,.61,.62),BIO,.23,.13,.5),e((.66,.36,.88,.72),BIO,.46,.13,.5),e((.43,.83,.57,.91),GOLD,.70,.13,.62),e((.1,.77,.17,.89),BIO,.82,.08,.36),e((.83,.77,.9,.89),BIO,.91,.08,.36)],
 'janus': [r((.14,.28+j*.065,.43,.305+j*.065),HOT,j*.08,.20,.48) for j in range(7)]+[r((.57,.28+j*.065,.86,.305+j*.065),ICE,.5-j*.08,.08,.35) for j in range(7)]+[e((.46,.46,.54,.56),GOLD,.45,.05,.28)],
 'zephyr':[e((.15+j*.10,.43,.25+j*.10,.56),BIO,j*.12,.07,.45) for j in range(7)]+[e((.10,.28,.19,.38),VIO,.2),e((.81,.28,.90,.38),VIO,.7),e((.10,.71,.19,.81),VIO,.45),e((.81,.71,.90,.81),VIO,.95)],
 'aurora':[e((x-.035,y-.055,x+.035,y+.055),ICE if i%2==0 else VIO,min(i,7-i)*.13,.09,.65) for i,(x,y) in enumerate([(.12,.63),(.18,.39),(.29,.25),(.40,.16),(.60,.16),(.71,.25),(.82,.39),(.88,.63)])],
 'endurance':[e((.13,.34,.38,.68),TEAL,0,.17,.34),e((.62,.34,.87,.68),TEAL,.5,.17,.34)]+[e((x-.035,y-.045,x+.035,y+.045),TEAL,i*.12,.07,.48) for i,(x,y) in enumerate([(.22,.74),(.27,.83),(.36,.88),(.45,.88),(.55,.88),(.64,.88),(.73,.83),(.78,.74)])]+[r((.46,.41,.54,.52),GOLD,.28,.08,.36)],
 'resonance':[e((.30,.365,.70,.46),RED,0,.19,.38),e((.30,.50,.70,.60),RED,.18,.19,.38),r((.445,.065,.56,.155),RED,.32,.12,.38),r((.095,.47,.145,.55),RED,.46,.13,.38),r((.855,.47,.905,.55),RED,.46,.13,.38),r((.44,.745,.56,.82),RED,.65,.16,.43),r((.42,.315,.58,.34),RED,.14,.12,.35),r((.42,.46,.58,.485),RED,.32,.12,.35),r((.42,.61,.58,.635),RED,.50,.12,.35)],
 'resonance-coupling':[r((.40,.23,.60,.66),RED,.65,.16,.47)],
 'gleba':[e((.27,.28,.73,.68),BIO,.2,.08,.23)],
 'aquilo':[r((.69,.24,.83,.72),ICE,.1,.07,.18)],
 'vulcanus':[e((.27,.36,.75,.68),HOT,.15,.035,.15)],
 'fulgora':[e((.24,.22,.76,.76),VIO,.15,.045,.18)],
}
@lru_cache(maxsize=256)
def masks(key,w,h):
 out=[]
 for shape,box,color,phase,base,amp,sharp in REGIONS.get(key,()):
  m=Image.new('L',(w,h));d=ImageDraw.Draw(m);coords=tuple(round(v*n) for v,n in zip(box,(w-1,h-1,w-1,h-1)))
  (d.ellipse if shape=='ellipse' else d.rectangle)(coords,fill=255)
  m=m.filter(ImageFilter.GaussianBlur(max(.7,min(w,h)*.019)))
  out.append((np.array(m,dtype=np.float32)/255,np.array(color,np.float32),phase,base,amp,sharp))
 return out

def pulse(t,phase,sharp):return (.5+.5*math.cos(2*math.pi*(t-phase)))**sharp

def component(im,key,frame,resonant=False):
 a=np.asarray(im,dtype=np.float32)/255;w,h=im.size;out=np.zeros((h,w,3),np.float32)
 value=.40+.60*a[:,:,:3].max(axis=2);t=frame/64
 for m,col,phase,base,amp,sharp in masks(key,w,h):
  k=(base+amp*pulse(t,phase,sharp))*m*a[:,:,3]*value
  out+=col[None,None,:]*k[:,:,None]
  if resonant and key in ('afterburner','chimera','janus','zephyr','aurora','endurance'):
   out+=np.array(RED,np.float32)*(.17*pulse(t,phase+.27,5)*m*a[:,:,3]*value)[:,:,None]
 return np.clip(out,0,255)
