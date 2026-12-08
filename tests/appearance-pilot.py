from pathlib import Path
import struct
p=Path(__file__).resolve().parents[1]/'assets/graphics/thruster-appearance'
base=('vulcanus','fulgora','gleba','aquilo','afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery')
models=base+tuple(m+'-r3' for m in base)+('resonance-r3',)
for model in base+('resonance-r3',):
 for i in (1,2):
  with (p/'complete'/f'{model}-overlay-{i}.png').open('rb') as f:header=f.read(29)
  assert header[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',header[16:24])==(2112,2168) and header[25]==6
for model in models:
 for i in (1,2):
  with (p/'complete'/f'{model}-light-{i}.png').open('rb') as f:header=f.read(29)
  assert header[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',header[16:24])==(3072,3328) and header[25]==2
assert len(list((p/'complete').glob('*.png')))==64
for name in base+('resonance','resonant'):
 with (p/f'{name}-marker.png').open('rb') as f:header=f.read(29)
 assert struct.unpack('>II',header[16:24])==(64,64)
print('PASS: 64 native-sized overlay and light atlases and 12 legacy icon markers')
