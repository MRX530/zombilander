#!/usr/bin/env python3
"""Fetch CC0 candidate GLBs to a review-only directory. Never silently ship an unreviewed shell."""
import hashlib, json, struct, urllib.request
from pathlib import Path
ASSETS = [
  {
    "key": "coastal_zinc",
    "page": "https://mint.gg/free-3d-models/beach-house-on-stilts",
    "sha": "04b6eb3f9fe5a3f7ca3e5a74e5e44dbf4c9d64a53b0324793bbdaa581ad74d8e",
    "triangles": 19894
  },
  {
    "key": "urban_concrete",
    "page": "https://mint.gg/free-3d-models/brutalist-concrete-house",
    "sha": "7bde6232ca5c365e285496ba2423b04f9c67b8de1f2dcc694bb9583647f5a43d",
    "triangles": 19016
  },
  {
    "key": "urban_villa",
    "page": "https://mint.gg/free-3d-models/mediterranean-villa",
    "sha": "9055f652a78d114ad2b700e65979cc988edf9f68e96235dbb830986099cff3ed",
    "triangles": 18888
  },
  {
    "key": "small_house",
    "page": "https://mint.gg/free-3d-models/one-story-small-house",
    "sha": "cc72b1a2b08bb09ce81db83231d256198d172394d0d983e3bb99cec8fb9dc5be",
    "triangles": 18904
  }
]
out=Path("build/housing-r2/models")
out.mkdir(parents=True,exist_ok=True)
records=[]
for asset in ASSETS:
    url="https://cdn.mint.gg/owned-artifacts/"+asset["sha"]
    target=out/(asset["key"]+".glb")
    with urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Zombilander asset review"}),timeout=60) as response:
        data=response.read(10*1024*1024+1)
    if len(data)>10*1024*1024 or data[:4]!=b"glTF":
        raise RuntimeError("Invalid GLB "+asset["key"])
    if struct.unpack_from("<I",data,8)[0]!=len(data):
        raise RuntimeError("Invalid length")
    n,kind=struct.unpack_from("<II",data,12)
    if kind!=0x4e4f534a: raise RuntimeError("Missing GLTF JSON")
    gltf=json.loads(data[20:20+n])
    triangles=0
    for mesh in gltf.get("meshes",[]):
        for primitive in mesh["primitives"]:
            if primitive.get("mode",4)==4:
                index=primitive.get("indices",primitive["attributes"]["POSITION"])
                triangles+=gltf["accessors"][index]["count"]//3
    if triangles!=asset["triangles"]:
        raise RuntimeError("Unexpected triangle count "+asset["key"]+" "+str(triangles))
    target.write_bytes(data)
    records.append(dict(asset,license="CC0-1.0",download_url=url,sha256=hashlib.sha256(data).hexdigest(),bytes=len(data),measured_triangles=triangles))
    print("VERIFIED",asset["key"],triangles,len(data))
(out/"manifest.json").write_text(json.dumps(records,indent=2))
