"""Bake a metric, non-repeating exterior atlas and finite-radius ambient
occlusion from the original CC0 house mesh. No renderer-specific lightmap.
Requires numpy, Pillow, scipy. Run from project root. Original GLB unchanged.
"""
import json, math, struct, hashlib
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
R=Path('assets/models/house_model'); OUT=R/'baked'; OUT.mkdir(exist_ok=True)
N=768; PAD=8; SIZE=N*3; rng=np.random.default_rng(19403)
raw=(R/'casa_modelo.glb').read_bytes(); n,_=struct.unpack_from('<II',raw,12); meta=json.loads(raw[20:20+n]); buf=bytearray(raw[28+n:]); assert meta['buffers'][0]['byteLength']<=len(buf)
def read(k):
 a=meta['accessors'][k]; v=meta['bufferViews'][a['bufferView']]; dt={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']];return np.frombuffer(buf,dtype=dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).copy().reshape(-1,c)
# Chart 0 rear,1 front,2 left,3 right,4 roof,5 gallery top,6 gallery underside,7 masonry tops,8 trim undersides. Each outer wall has its own layout.
def chart_uv(p,n,chart):
 if chart in (0,1): u=(p[:,0]+3.5)/7; v=1-(p[:,1]+.9)/4.5
 elif chart in (2,3): u=(p[:,2]+4.5)/9; v=1-(p[:,1]+.9)/4.5
 elif chart==5 or chart==6: u=(p[:,2]+2.15)/4.3; v=(p[:,0]+4.5)/1.65
 else: u=(p[:,0]+4.5)/8; v=(p[:,2]+4.5)/9
 a=np.stack([u,v],1).clip(0,1); return ((a*(N-2*PAD-1)+PAD)+np.array([chart%3,chart//3])*N)/SIZE
# Rasterize the actual original triangle surfaces into a conservative voxel grid.
# Offset and finite ray lengths prevent own-surface hits; distance weighted AO.
pitch=.065; origin=np.array([-5.4,-1.2,-5.2]); dims=np.array([155,96,160]); occ=np.zeros(tuple(dims),bool)
triangles=[]
for m in meta['meshes']:
 for q in m['primitives']:
  if q['material']==12: continue # hidden original zinc; reconstruct gallery below
  p=read(q['attributes']['POSITION']); idx=read(q['indices']).reshape(-1,3); triangles.extend(p[idx])
for z0,z1 in [(-2.04,-.72),(-.70,.68),(.70,2.04)]:
 a=np.array([-2.92,2.46,z0]); b=np.array([-4.4,2.09,z0]); c=np.array([-4.4,2.09,z1]); d=np.array([-2.92,2.46,z1]);triangles.extend([[a,b,c],[a,c,d]])
for tri in np.array(triangles):
 steps=max(1,int(np.ceil(np.max(np.linalg.norm(tri-np.roll(tri,1,axis=0),axis=1))/pitch*1.5)))
 i,j=np.triu_indices(steps+1); u=i/steps;v=(j-i)/steps;pts=tri[0]+u[:,None]*(tri[1]-tri[0])+v[:,None]*(tri[2]-tri[0]); ix=np.floor((pts-origin)/pitch).astype(int);ix=ix[np.all((ix>=0)&(ix<dims),axis=1)];occ[tuple(ix.T)]=True
# Low-resolution AO sampled from 20 cosine-distributed rays over the outward hemisphere.
def world(chart,u,v):
 if chart in (0,1): return np.stack([u*7-3.5,(1-v)*4.5-.9,np.full_like(u,-4.04 if chart==0 else 4.04)],-1),np.array([0,0,-1 if chart==0 else 1])
 if chart in (2,3): return np.stack([np.full_like(u,-3.04 if chart==2 else 3.04),(1-v)*4.5-.9,u*9-4.5],-1),np.array([-1 if chart==2 else 1,0,0])
 if chart in (5,6):
  x=v*1.65-4.5;return np.stack([x,2.46-(abs(x)-2.92)*.25+(.04 if chart==5 else -.07),u*4.3-2.15],-1),np.array([-.25,1,0])*(1 if chart==5 else -1)
 return np.stack([u*8-4.5,np.full_like(u,2.88 if chart==4 else 2.63),v*9-4.5],-1),np.array([0,1 if chart!=8 else -1,0])
def bake_ao(chart):
 t=(np.arange(160)+.5)/160;u,v=np.meshgrid(t,t);p,n=world(chart,u,v);n=n/np.linalg.norm(n);s=np.cross(n,[0,0,1] if abs(n[2])<.9 else [1,0,0]);s/=np.linalg.norm(s);b=np.cross(n,s);p=p+n*.095; shade=np.zeros(u.shape)
 for k in range(20):
  a=(k+.5)/20;phi=k*2.399963;d=n*np.sqrt(1-a)+(s*np.cos(phi)+b*np.sin(phi))*np.sqrt(a);hit=np.zeros(u.shape)
  for dist in np.arange(.07,1.22,.065):
   q=np.floor((p+d*dist-origin)/pitch).astype(int);valid=np.all((q>=0)&(q<dims),axis=-1);q=np.clip(q,0,dims-1);yes=valid & occ[q[:,:,0],q[:,:,1],q[:,:,2]];hit=np.maximum(hit,yes*(1-dist/1.25))
  shade+=hit
 return np.asarray(Image.fromarray(np.uint8(np.clip(1-.65*shade/20,.48,1)*255)).resize((N-2*PAD,N-2*PAD),Image.Resampling.BILINEAR),float)/255
# Source photographs supply aggregate and grain, not repeated tiled colors.
def photo(name,chart):
 im=Image.open(R/(name+'.jpg')).convert('RGB');w,h=im.size; x=int((chart%3)*w*.08);y=int((chart//3)*h*.07);im=im.crop((x,y,w-int(w*.08),h-int(h*.08))).resize((N-2*PAD,N-2*PAD),Image.Resampling.LANCZOS);return np.asarray(im,float)/255
M=N-2*PAD;t=(np.arange(M)+.5)/M;u,v=np.meshgrid(t,t);col=np.zeros((SIZE,SIZE,3),np.uint8);normal=np.zeros_like(col);ao=np.zeros((SIZE,SIZE),np.uint8)
def noise(k):
 return np.asarray(Image.fromarray(np.uint8(rng.random((k,k))*255)).resize((M,M),Image.Resampling.BICUBIC),float)/255
def mix(a,b,f): return a*(1-f[...,None])+np.asarray(b)*f[...,None]
for chart in range(9):
 p,n=world(chart,u,v); x,y,z=p.transpose(2,0,1); fine=noise(175); med=noise(38); broad=noise(9); grain=rng.random((M,M));h=(fine-.5)*.055
 occmap=bake_ao(chart)
 if chart<4:
  q=photo('wall',chart); lum=q.mean(2); along=x if chart<2 else z
  base=np.array([.43,.51,.45])[None,None,:]*(.85+.26*lum[...,None]+.12*(fine-.5)[...,None]); base=np.broadcast_to(base,(M,M,3)).copy()
  # Moisture comes from actual sill positions and parapet, flowing down.
  streak=np.zeros_like(u)
  for at,top,width,length in [(-1.55,2.73,.10,1.55),(1.65,2.71,.12,1.15),(-2.65,2.66,.07,1.25),(.2,2.69,.08,.78),(2.9,2.67,.07,1.5)]:
   if chart>=2: at*=1.26
   dy=top-y;streak=np.maximum(streak,np.exp(-((along-at+.04*np.sin(y*9))/width)**2)*np.clip(1-dy/length,0,1)*(dy>=0))
  rising=np.clip((.44+.16*med-y)/.65,0,1)*(.35+.35*broad)
  flakes=np.clip((med*.6+fine*.4-.61)*8,0,1)*(.38+.56*np.clip(rising+streak,0,1));base=mix(base,[.65,.61,.52],flakes);h-=flakes*.22
  base=mix(base,[.31,.34,.27],np.clip(streak*.42+rising*.58,0,.52));base=mix(base,[.54,.55,.49],np.clip((.40-y)*1.1,0,.44))
 elif chart==4:
  q=photo('concrete',chart);lum=q.mean(2);base=np.array([.46,.46,.43])[None,None,:]*(.90+.18*lum[...,None]+.055*(fine-.5)[...,None]);base=np.broadcast_to(base,(M,M,3)).copy()
  edge=np.minimum(3.0-abs(x),4.0-abs(z)); border=np.clip((.48-edge+.10*(med-.5))/.48,0,1); tank=np.exp(-((x+1.78)**2+(z+2.62)**2)/.63);drain=np.exp(-((x-1.92-.10*np.sin(z*1.8))/.23)**2)*np.clip((-z+.8)/4.4,0,1);puddle=np.clip(1-((x-1.8)**2/.95+(z+2.75)**2/1.7)+.32*(med-.5),0,1)
  damp=np.clip(np.maximum.reduce([border*.73,tank*.45,drain*.48,puddle*.53])*(.77+.45*fine),0,.62);base=mix(base,[.28,.30,.25],damp);base*=1+.025*(grain-.5)[...,None];h+=(lum-.5)*.045
  # Fracture network in texture height: tapering irregular fissures with exposed grain and chipped edges, no black floating polyline.
  mask=Image.new('L',(M,M));draw=ImageDraw.Draw(mask)
  for start in [(-.42,2.9),(2.58,.82),(-2.75,-1.28)]:
   xx,zz=start
   for j in range(10):
    nx=xx+rng.uniform(-.19,.19);nz=zz-rng.uniform(.10,.30)
    if abs(nx)>2.86 or abs(nz)>3.8:break
    a=((xx+4.5)/8*M,(zz+4.5)/9*M);b=((nx+4.5)/8*M,(nz+4.5)/9*M);draw.line([a,b],fill=int(190-8*j),width=max(1,int(3-j*.22)))
    if j%3==1:draw.line([b,((nx+.22+4.5)/8*M,(nz-.13+4.5)/9*M)],fill=100,width=1)
    xx,zz=nx,nz
  f=np.asarray(mask,float)/255;chip=np.clip(gaussian_filter(f,1.5)*2.4,0,.46)*(.65+fine*.6);base=mix(base,[.48,.43,.36],chip);base=mix(base,[.30,.29,.24],f*.68);h-=gaussian_filter(f,.55)*.75
 elif chart in (5,6):
  q=photo('zinc',chart);lum=q.mean(2);base=np.array([.54,.54,.51])[None,None,:]*(.80+.30*lum[...,None]+.09*(fine-.5)[...,None]);base=np.broadcast_to(base,(M,M,3)).copy();edge=np.clip((-x-3.9)/.55,0,1);seam=np.maximum.reduce([np.exp(-((z-s)/.08)**2) for s in [-2.04,-.71,.69,2.04]]);flow=np.clip((med*.52+broad*.48-.38)*2.4,0,.80);rust=np.clip(flow+edge*.28+seam*.28,0,.78)*(.72+.35*fine);base=mix(base,[.48,.27,.17],rust);h+=(lum-.5)*.14
 else:
  q=photo('concrete',chart);base=np.array([.57,.56,.51])[None,None,:]*(.83+.29*q.mean(2)[...,None]+.10*(fine-.5)[...,None]);base=np.broadcast_to(base,(M,M,3)).copy()
 dy,dx=np.gradient(h);nn=np.stack([-dx*1.6,-dy*1.6,np.ones_like(dx)],2);nn/=np.linalg.norm(nn,axis=2,keepdims=True)
 def put(dst,arr):
  padding=((PAD,PAD),(PAD,PAD))+(((0,0),) if arr.ndim==3 else ()); dst[chart//3*N:(chart//3+1)*N,chart%3*N:(chart%3+1)*N]=np.pad(np.uint8(np.clip(arr,0,1)*255+.5),padding,mode='edge')
 put(col,base);put(normal,nn*.5+.5);put(ao,occmap)
Image.fromarray(col).save(OUT/'exterior_albedo.jpg',quality=94,subsampling=0);Image.fromarray(normal).save(OUT/'exterior_normal.png');Image.fromarray(ao).save(OUT/'exterior_ao.png')
# Assign dedicated secondary UVs to actual triangles. Split vertices at chart seams;
# keep original UVs, normals, winding and material names untouched.
def append(a,kind,target):
 global buf
 while len(buf)%4:buf.append(0)
 off=len(buf); data=a.tobytes();buf.extend(data); vi=len(meta['bufferViews']);meta['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(data),'target':target}); acc={'bufferView':vi,'componentType':5126 if a.dtype.kind=='f' else 5125,'count':len(a),'type':kind};
 if kind=='VEC3' and target==34962:acc.update(min=a.min(0).tolist(),max=a.max(0).tolist())
 ai=len(meta['accessors']);meta['accessors'].append(acc);return ai
for mesh in meta['meshes']:
 for q in mesh['primitives']:
  if q['material'] not in (0,2,3,6,7):continue
  attrs=q['attributes'];p=read(attrs['POSITION']);n=read(attrs['NORMAL']);idx=read(q['indices']).reshape(-1,3);tri=p[idx];fn=n[idx].mean(1);fc=tri.mean(1);domin=np.argmax(abs(fn),axis=1);chart=np.where(domin==2,np.where(fn[:,2]<0,0,1),np.where(domin==0,np.where(fn[:,0]<0,2,3),np.where(fn[:,1]<0,8,np.where((fc[:,1]>2.82)&(fc[:,1]<2.90)&(abs(fc[:,0])<3.15)&(abs(fc[:,2])<4.15),4,7))))
  flat=idx.ravel();ch=np.repeat(chart,3);uv=np.zeros((len(flat),2),'<f4')
  for c in range(9):
   sel=ch==c;uv[sel]=chart_uv(p[flat[sel]],n[flat[sel]],c)
  for key in list(attrs):
   if key=='TEXCOORD_1':continue
   a=read(attrs[key])[flat].astype('<f4');attrs[key]=append(a,'VEC'+str(a.shape[1]),34962)
  attrs['TEXCOORD_1']=append(uv,'VEC2',34962);q['indices']=append(np.arange(len(flat),dtype='<u4'),'SCALAR',34963)
meta['buffers'][0]['byteLength']=len(buf);js=json.dumps(meta,separators=(',',':')).encode();js+=b' '*((-len(js))%4);buf+=b'\0'*((-len(buf))%4);out=struct.pack('<III',0x46546c67,2,12+8+len(js)+8+len(buf))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(buf),0x004e4942)+buf;(OUT/'casa_modelo_uv.glb').write_bytes(out)
print('BAKED_ATLAS',json.dumps({'size':SIZE,'charts':9,'ray_count':20,'ao_radius_m':1.25,'voxel_pitch_m':pitch,'occupied_voxels':int(occ.sum()),'files':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in OUT.iterdir() if not p.name.endswith('.import')}}))
