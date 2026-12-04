"""Acquire official CC0 photographic textures; lock every downloaded byte."""
from pathlib import Path
import urllib.request,json,hashlib
from PIL import Image,ImageOps,ImageEnhance
import numpy as np
root=Path("assets/models/house_model")
root.mkdir(parents=True,exist_ok=True)
src=root/"source"
src.mkdir(exist_ok=True)
lock={}
def fetch(url,maxsize=100*1024*1024):
 req=urllib.request.Request(url,headers={"User-Agent":"Zombilander house-model/1.0"})
 with urllib.request.urlopen(req,timeout=75) as r: data=r.read(maxsize+1)
 if len(data)>maxsize:raise ValueError("budget exceeded")
 return data
def acquire(asset,key):
 meta={}
 try:meta=json.loads(fetch("https://api.polyhaven.com/files/"+asset,2*1024*1024))
 except Exception as e:print("metadata",asset,e)
 print("MAP_KEYS",asset,list(meta))
 aliases=["diff","diffuse","albedo","color"] if key=="diff" else ["nor_gl","normal_gl","normal"]
 entry=None
 for alias in aliases:
  maps=meta.get(alias,{}).get("1k",{})
  entry=maps.get("jpg") or maps.get("png")
  if entry:break
 candidates=[]
 if entry:candidates.append((entry["url"],entry))
 for ext in ["jpg","png"]:
  candidates.append(("https://dl.polyhaven.org/file/ph-assets/Textures/"+ext+"/1k/"+asset+"/"+asset+"_"+key+"_1k."+ext,None))
 for url,e in candidates:
  try:
   data=fetch(url,20*1024*1024)
   if e:assert len(data)==e["size"] and hashlib.md5(data).hexdigest()==e["md5"].lower()
   import io
   im=Image.open(io.BytesIO(data));im.verify()
   path=src/(asset+"_"+key+"."+url.rsplit(".",1)[1])
   path.write_bytes(data);lock[path.name]={"url":url,"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data)}
   return path
  except Exception as ex:print("SOURCE_RETRY",url,str(ex))
 # Use only existing verified CC0 repository maps; explicitly record fallback.
 kind={"worn_plaster_wall":"plaster_worn","worn_corrugated_iron":"metal","worn_concrete_floor":"ground"}[asset]
 name="albedo" if key=="diff" else "normal"
 p=Path("assets/textures/terrain_cc0")/kind/(name+".jpg")
 data=p.read_bytes();path=src/(asset+"_"+key+".jpg");path.write_bytes(data)
 lock[path.name]={"fallback_repository_path":str(p),"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data)}
 print("FALLBACK_CC0",asset,key,str(p))
 return path
for asset in ["worn_plaster_wall","worn_corrugated_iron","worn_concrete_floor"]:
 for key in ["diff","nor_gl"]:
  acquire(asset,key)
def grade(srcfile,dest,tint,amount=.7):
 im=Image.open(srcfile).convert("RGB").resize((1024,1024),Image.Resampling.LANCZOS)
 a=np.asarray(im,dtype=np.float32)/255
 lum=a[:,:,0]*.25+a[:,:,1]*.55+a[:,:,2]*.2
 color=np.array(tint,dtype=np.float32)/255
 # Preserve source pores, stains and damage; neutralize baked tint only.
 normalized=np.clip(lum/max(.1,float(np.median(lum))),.35,1.35)
 b=np.clip(a*(1-amount)+color[None,None,:]*normalized[:,:,None]*amount,0,1)
 Image.fromarray(np.uint8(b*255)).save(root/(dest+".jpg"),quality=92)
def find(asset,key):return next(src.glob(asset+"_"+key+".*"))
for name,tint in [("wall",(132,151,136)),("wall_warm",(147,151,133)),("cream",(184,179,157)),("plinth",(101,112,99))]:
 grade(find("worn_plaster_wall","diff"),name,tint)
grade(find("worn_concrete_floor","diff"),"concrete",(133,132,118),.65)
grade(find("worn_corrugated_iron","diff"),"zinc",(113,119,114),.42)
for asset,out in [("worn_plaster_wall","wall_normal"),("worn_concrete_floor","concrete_normal"),("worn_corrugated_iron","zinc_normal")]:
 Image.open(find(asset,"nor_gl")).convert("RGB").save(root/(out+".jpg"),quality=94)
(root/"source-lock.json").write_text(json.dumps(lock,indent=2,sort_keys=True)+"\n")
print("PHOTO_SOURCES",json.dumps(lock))
