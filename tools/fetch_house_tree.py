"""Retrieve the CC0 original 1K island-tree glTF and verify publisher MD5."""
import pathlib,json,hashlib,urllib.request
root=pathlib.Path("/tmp/island-tree-02");root.mkdir(exist_ok=True)
def get(url,limit):
 req=urllib.request.Request(url,headers={"User-Agent":"Zombilander/1.0 (art test)"})
 with urllib.request.urlopen(req,timeout=90) as r:data=r.read(limit+1)
 if len(data)>limit:raise ValueError("Asset size limit")
 return data
meta=json.loads(get("https://api.polyhaven.com/files/island_tree_02",2*1024*1024))
record=meta["gltf"]["1k"]["gltf"]
items={"model.gltf":record,**record["include"]}
lock={}
total=0
for name,e in items.items():
 p=pathlib.PurePosixPath(name)
 assert not p.is_absolute() and ".." not in p.parts
 total+=int(e["size"]);assert total<220*1024*1024
 data=get(e["url"],int(e["size"]))
 assert len(data)==e["size"] and hashlib.md5(data).hexdigest()==e["md5"].lower()
 dst=root/p;dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(data)
 lock[name]={"url":e["url"],"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data)}
(root/"source-lock.json").write_text(json.dumps(lock,indent=2)+"\n")
print("TREE_SOURCE_BYTES",total)
