"""Four individual metric facades made from existing CC0 plaster scans.
Masks follow the built windows, eaves, plinth and water outlet; no repeated
whole-wall tile texture is projected on the authored facade at runtime.
"""
from pathlib import Path
from PIL import Image
import numpy as np
import hashlib, json
root=Path(__file__).resolve().parents[1]; out=root/'assets/models/house_tile_variant'
src=root/'assets/textures/terrain_cc0/plaster_worn/albedo.jpg'
peeled=root/'assets/models/house_model/wall_warm.jpg'
concrete=root/'assets/models/house_model/concrete.jpg'
W,H=1024,512; pad=4
atlas=Image.new('RGB',(W*2,H*2))
normal_atlas=Image.new('RGB',(W*2,H*2),(128,128,255))
normal_source=root/'assets/textures/terrain_cc0/plaster_worn/normal.jpg'
source_normal=Image.open(normal_source).convert('RGB')
base_src=Image.open(src).convert('RGB'); peel_src=Image.open(peeled).convert('RGB'); con_src=Image.open(concrete).convert('RGB')
openings=[[-1.68,1.68],[-1.4,1.4],[-2.0,1.70],[-2.0,1.70]]
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def noise(seed,w,h):
 rng=np.random.default_rng(seed); im=Image.fromarray(np.uint8(rng.random((h,w))*255));return np.asarray(im.resize((W-2*pad,H-2*pad),Image.Resampling.BICUBIC),np.float32)/255.
for side in range(4):
 width=6. if side<2 else 8.; yy,xx=np.mgrid[0:H-2*pad,0:W-2*pad]; u=xx/(W-2*pad-1)*width-width*.5;y=2.628*(1-yy/(H-2*pad-1)); coarse=noise(3301+side,21,9); fine=noise(8603+side,97,43); streak=noise(6821+side,80,5)
 scan=base_src.rotate(side*90).resize((W-2*pad,H-2*pad),Image.Resampling.LANCZOS)
 detail=np.asarray(scan,np.float32); lum=detail@np.array([.299,.587,.114]); mean=np.mean(lum)
 # Warm limewash, retaining real plaster grain rather than an untextured tint.
 paint=np.array([183.,165.,132.])[None,None,:]*(.92+.13*coarse[:,:,None]); paint=paint*(.96+.12*(lum/mean)[:,:,None])
 # Expose scanned underlying plaster only where water can penetrate.
 low=1-smooth(.08,.60+.52*(coarse-.5),y); upper=smooth(2.06,2.59,y)*(.35+.65*streak)
 sill=np.zeros_like(y)
 for center in openings[side]:
  sill=np.maximum(sill,np.exp(-((u-center)/.62)**4)*np.exp(-((y-.82)/.39)**2))
 near_corner=(1-smooth(.06,.52,width*.5-np.abs(u)))*(.28+.62*coarse)
 moisture=np.maximum.reduce([low*.9,upper*.68,sill*.64,near_corner*.60])
 if side==2:
  drain=np.exp(-((u+3.58)/.26)**2)*(1-smooth(1.6,2.45,y));moisture=np.maximum(moisture,drain*.68)
 # Four different photographic crops, without the photographed seam on x>650.
 patch=peel_src.crop((0,0,642,1024)).rotate(180 if side%2 else 0).resize((W-2*pad,H-2*pad),Image.Resampling.LANCZOS)
 pl=np.asarray(patch,np.float32)@np.array([.299,.587,.114]); pl=pl/max(1,np.percentile(pl,80)); chipped=(1-smooth(.68,.98,pl))
 damage=smooth(.46,.75,moisture*.66+chipped*.39+fine*.12)
 mineral=np.array([111.,103.,87.])[None,None,:]*(.77+.36*pl[:,:,None]);paint=paint*(1-damage[:,:,None]*.83)+mineral*(damage[:,:,None]*.83)
 # Rain marks follow actual frames and water paths rather than a horizontal
 # band. Large chipped islands expose aggregate, with smaller flaked edges.
 streaks=np.zeros_like(y)
 for center in openings[side]:
  for offs in [-.38,.33]:
   path=center+offs+.065*np.sin(y*4.1+side)
   streaks=np.maximum(streaks,np.exp(-((u-path)/.12)**2)*smooth(.26,.60,y)*(1-smooth(.94,1.29,y)))
 if side==2: streaks=np.maximum(streaks,np.exp(-((u+3.58+.07*np.sin(y*8))/.18)**2)*smooth(.1,.35,y))
 streaks*=.45+.55*streak
 paint=paint*(1-streaks[:,:,None]*.27)+np.array([91.,86.,68.])*streaks[:,:,None]*.27
 # Two restrained areas of limewash lost to rain at the wall base.
 positions=[(1.9,.64),(-.8,.4),(.38,.55),(-2.1,.63)]
 cx,cy=positions[side]; patch=np.sqrt(((u-cx)/.57)**2+((y-cy)/.30)**2)+(fine-.5)*.95+(coarse-.5)*.45
 flakes=1-smooth(.56,.96,patch)
 paint=paint*(1-flakes[:,:,None]*.67)+mineral*flakes[:,:,None]*.67
 # Streaks, fine surface variation and dust at the real ground line.
 damp=np.clip(moisture*(.19+.23*streak),0,.46);dirt=np.array([83.,80.,64.]);paint=paint*(1-damp[:,:,None])+dirt*damp[:,:,None]
 texture=np.asarray(con_src.rotate(side*90).resize((W-2*pad,H-2*pad),Image.Resampling.LANCZOS),np.float32);grain=texture@np.array([.299,.587,.114]);paint*=np.clip(.92+.10*grain/np.mean(grain),.93,1.08)[:,:,None]
 data=np.uint8(np.clip(paint,0,255));data=np.pad(data,((pad,pad),(pad,pad),(0,0)),mode='edge');atlas.paste(Image.fromarray(data),(side%2*W,side//2*H))
 # The measured plaster normal is combined with shallow flake relief from
 # the same damage mask as the color. Surface relief is restrained to mm.
 normal=np.asarray(source_normal.resize((W-2*pad,H-2*pad),Image.Resampling.LANCZOS),np.float32)/127.5-1.
 height=(1-damage*.87-flakes*.13)*.0045
 dv,du=np.gradient(height,2.628/(H-2*pad-1),width/(W-2*pad-1))
 normal[:,:,0]=normal[:,:,0]*.30-du*.85
 normal[:,:,1]=normal[:,:,1]*.30+dv*.85
 normal[:,:,2]=np.maximum(.60,normal[:,:,2]); normal/=np.maximum(np.linalg.norm(normal,axis=2,keepdims=True),.0001)
 ndata=np.uint8(np.clip((normal+1)*127.5,0,255));ndata=np.pad(ndata,((pad,pad),(pad,pad),(0,0)),mode='edge');normal_atlas.paste(Image.fromarray(ndata),(side%2*W,side//2*H))
file=out/'facade_unique.jpg';atlas.save(file,quality=94,subsampling=0)
normal_file=out/'facade_relief.png';normal_atlas.save(normal_file,optimize=True)
(out/'facade-source-lock.json').write_text(json.dumps({'inputs':{str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [src,peeled,concrete,normal_source]},'output_sha256':hashlib.sha256(file.read_bytes()).hexdigest(),'normal_sha256':hashlib.sha256(normal_file.read_bytes()).hexdigest(),'facades':4,'widths_m':[6,6,8,8],'height_m':2.628,'license':'derived from existing project CC0 plaster and concrete resources'},indent=2)+'\n')
print('FACADE_ATLAS',atlas.size)
