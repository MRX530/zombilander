"""Build individually UV-mapped clay samples from verified CC0 scans.
The rectangles are measured inside actual tiles, never across two joints.
Source maps are supplied by the caller; generated assets are self-contained.
"""
from pathlib import Path
import argparse, hashlib, json
import numpy as np
from PIL import Image, ImageEnhance
P=argparse.ArgumentParser();P.add_argument('source',type=Path);P.add_argument('output',type=Path);a=P.parse_args();a.output.mkdir(parents=True,exist_ok=True)
manifest=json.loads((a.source/'manifest.json').read_text())
# measured on the 850px preview, with a margin from the photographed joints
samples=[('roof_09',x,y,w,h) for x,y,w,h in [(60,63,59,110),(140,65,57,110),(218,65,62,110),(299,65,57,110),(380,65,56,110),(457,68,56,110),(533,67,56,110),(611,64,57,110),(692,64,57,110),(770,64,55,110),(138,339,57,105),(216,339,58,105),(378,339,56,105),(456,339,54,105),(614,340,55,105),(690,340,56,105)]]
# Slight normalization per patch controls distracting checkerboard contrasts.
cell=256; pad=8
for kind in ['diff','arm','nor_gl']:
 atlas=Image.new('RGB',(cell*4,cell*4))
 for idx,(src,x,y,w,h) in enumerate(samples):
  name=src+'_'+kind+'.jpg';f=a.source/name
  assert hashlib.sha256(f.read_bytes()).hexdigest()==manifest[name]['sha256'],name
  im=Image.open(f).convert('RGB');scale=im.width/850
  crop=im.crop(tuple(round(v*scale) for v in (x,y,x+w,y+h))).resize((cell-2*pad,cell-2*pad),Image.Resampling.LANCZOS)
  arr=np.array(crop,dtype=np.float32)
  if kind=='diff':
   lum=arr@np.array([.299,.587,.114]);mean=float(lum.mean());target=float(np.clip(mean,94,122));arr*=target/max(1,mean)
   # muted baked clay coloration while retaining the true scanned patina
   arr=arr*.91+np.array([12.,5.,-1.]);arr=np.clip(arr,0,255)
  elif kind=='nor_gl':
   arr=arr*.42+np.array([128,128,255])*.58
  arr=np.pad(np.uint8(np.clip(arr,0,255)),((pad,pad),(pad,pad),(0,0)),mode='edge')
  atlas.paste(Image.fromarray(arr),(idx%4*cell,idx//4*cell))
 out=a.output/('clay_'+kind+'.jpg');atlas.save(out,quality=94,subsampling=0)
(a.output/'source-lock.json').write_text(json.dumps({'license':'CC0','source':'https://polyhaven.com/a/roof_09','source_maps':{k:v for k,v in manifest.items() if k.startswith('roof_09_')},'crop_basis':850,'samples':samples,'generated':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in a.output.glob('*.jpg')}},indent=2)+'\n')
print('CLAY_ATLAS',len(samples),'samples',cell*4,'px')
