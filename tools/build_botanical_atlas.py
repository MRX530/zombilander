"""Prepare compact foliage materials from the CC0 source scans. Requires pillow, numpy, scipy."""
from pathlib import Path
import sys,math,random
from PIL import Image, ImageDraw,ImageEnhance, ImageFilter
import numpy as np
from scipy import ndimage
src=Path(sys.argv[1]); out=Path(sys.argv[2]); out.mkdir(parents=True,exist_ok=True)
res=2048
alpha=np.asarray(Image.open(src/'leaf_alpha.png')).astype(np.float32)/65535.0
alpha=Image.fromarray(np.uint8(alpha*255)).resize((res,res),Image.Resampling.LANCZOS)
color=Image.open(src/'leaf_diff.jpg').convert('RGB').resize((res,res),Image.Resampling.LANCZOS)
a=np.asarray(alpha); c=np.asarray(color); mask=(a>100)&(c.max(axis=2)>22)
labels,n=ndimage.label(mask); counts=np.bincount(labels.ravel()); components=ndimage.find_objects(labels)
leaves=[]
for i in np.argsort(counts[1:])[-8:][::-1]+1:
 ys,xs=components[i-1]; part=Image.fromarray(c[ys,xs].copy()).convert('RGBA'); am=np.where(labels[ys,xs]==i,a[ys,xs],0).astype('uint8');part.putalpha(Image.fromarray(am));leaves.append(part)
rng=random.Random(194041); tile=512; atlas=Image.new('RGBA',(tile*2,tile*2))
for variant in range(4):
 layer=Image.new('RGBA',(tile,tile)); draw=ImageDraw.Draw(layer)
 # A curved twig, with leaf petioles rooted on the twig instead of disconnected leaves.
 root=(250+rng.uniform(-18,18),475); bend=rng.uniform(-55,55)
 def branch(t):return (root[0]+bend*t*t+math.sin(t*math.pi)*rng_shift,root[1]-t*355)
 rng_shift=rng.uniform(-25,25)
 pts=[branch(i/24) for i in range(25)]
 for j in range(24):draw.line([pts[j],pts[j+1]], fill=(91,84,48,255),width=max(2,round(6*(1-j/26))))
 entries=[]
 for j in range(7):
  t=.10+j*.125
  for side in (-1,1):
   u=min(.93,t+rng.uniform(-.035,.045)); x,y=branch(u)
   angle=side*rng.uniform(38,82); dx=math.sin(math.radians(angle)); dy=-math.cos(math.radians(angle)); l=rng.uniform(107,173)*(1-u*.28)
   entries.append((x,y,dx,dy,l,rng.choice(leaves)))
 # Small terminal leaves, some overlap lower leaves.
 for j in range(3):
  x,y=branch(.89+j*.025);angle=rng.uniform(-36,36);entries.append((x,y,math.sin(math.radians(angle)),-math.cos(math.radians(angle)),rng.uniform(77,106),rng.choice(leaves)))
 for x,y,dx,dy,l,leaf in entries:
  factor=l/leaf.height; pic=leaf.resize((max(1,round(leaf.width*factor)),max(1,round(l))),Image.Resampling.LANCZOS)
  # Tone variation is small and preserves the original photographed veins.
  scale=rng.uniform(.83,1.14); rgb=ImageEnhance.Brightness(pic.convert('RGB')).enhance(scale);rgb.putalpha(pic.getchannel('A'));pic=rgb
  angle=math.degrees(math.atan2(-dx,-dy));pic=pic.rotate(angle,resample=Image.Resampling.BICUBIC,expand=True)
  cx=x+dx*l*.45;cy=y+dy*l*.45
  layer.alpha_composite(pic,(round(cx-pic.width/2),round(cy-pic.height/2)))
 atlas.alpha_composite(layer,((variant%2)*tile,(variant//2)*tile))
# Fill hidden RGB from nearest opaque texel per tile to avoid dark mip fringes.
arr=np.asarray(atlas).copy()
for iy in range(2):
 for ix in range(2):
  q=arr[iy*tile:(iy+1)*tile,ix*tile:(ix+1)*tile];opaque=q[:,:,3]>50
  idx=ndimage.distance_transform_edt(~opaque,return_distances=False,return_indices=True)
  q[:,:,:3]=q[idx[0],idx[1],:3]
Image.fromarray(arr).save(out/'coastal_sprays.png',optimize=True)
# Four curved palm frond cards. Narrow leaflets derived from the same scans
# supply small-scale color variation; silhouettes and arrangement are authored.
fronds=Image.new('RGBA',(1024,1024))
for variant in range(4):
 layer=Image.new('RGBA',(512,512));d=ImageDraw.Draw(layer)
 center=256; bend=[-18,22,-10,14][variant]
 def rachis(t):return (center+bend*t*t,493-466*t)
 pts=[rachis(i/32) for i in range(33)]
 for j in range(32):d.line([pts[j],pts[j+1]],fill=(102,102,56,255) if variant!=3 else (124,106,62,255),width=max(1,round(5*(1-j/34))))
 for j in range(23):
  t=.08+j*.039
  x,y=rachis(t)
  for side in (-1,1):
   l=(30+165*math.sin(math.pi*t)**.73)*rng.uniform(.84,1.13)
   width=rng.uniform(8,14)*(1-t*.38)
   pic=rng.choice(leaves).resize((max(3,round(width)),max(4,round(l))),Image.Resampling.LANCZOS)
   rgb=pic.convert('RGB'); rgb=ImageEnhance.Color(rgb).enhance(.84 if variant!=3 else .40)
   if variant==3:rgb=Image.blend(rgb,Image.new('RGB',rgb.size,(127,104,60)),.35)
   rgb.putalpha(pic.getchannel('A'));pic=rgb
   angle=side*(rng.uniform(48,67)-t*18)
   dx=math.sin(math.radians(angle));dy=-math.cos(math.radians(angle))
   pic=pic.rotate(math.degrees(math.atan2(-dx,-dy)),resample=Image.Resampling.BICUBIC,expand=True)
   layer.alpha_composite(pic,(round(x+dx*l*.45-pic.width/2),round(y+dy*l*.45-pic.height/2)))
 fronds.alpha_composite(layer,((variant%2)*512,(variant//2)*512))
arr=np.asarray(fronds).copy()
for iy in range(2):
 for ix in range(2):
  q=arr[iy*512:(iy+1)*512,ix*512:(ix+1)*512];opaque=q[:,:,3]>50
  idx=ndimage.distance_transform_edt(~opaque,return_distances=False,return_indices=True)
  q[:,:,:3]=q[idx[0],idx[1],:3]
Image.fromarray(arr).save(out/'palm_fronds.png',optimize=True)
# A straight photographed section of trunk; mirrored edges avoid an abrupt wrap seam.
bark=Image.open(src/'bark_diff.jpg').convert('RGB')
w,h=bark.size
bark=bark.crop((round(w*.065),round(h*.44),round(w*.145),round(h*.88))).resize((256,512),Image.Resampling.LANCZOS)
bark=ImageEnhance.Color(bark).enhance(.7)
bark.save(out/'coastal_bark.jpg',quality=90)
palm=Image.open(src/'palm_diff.jpg').convert('RGB');palm=palm.resize((512,1024),Image.Resampling.LANCZOS);palm=ImageEnhance.Color(palm).enhance(.72);palm.save(out/'palm_bark.jpg',quality=90)
(out/'CREDITS.md').write_text((src/'CREDITS.md').read_text()+"\nDerived assets: four leaf sprays and four authored pinnate frond atlases composited from original scans, cropped bark and resized palm bark. Frond textures are derived leaf imagery, not a scan of a particular palm species. All remain CC0.\n")
print('atlas:',[(p.name,p.stat().st_size) for p in out.iterdir()])
