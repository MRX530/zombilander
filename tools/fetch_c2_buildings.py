"""Download the three exact verified commercial GLBs, fail closed on changes."""
import hashlib,json,pathlib,struct,sys,urllib.request
SOURCE="https://vinish.dev/free-3d-models/abandoned-buildings"
BASE="https://vinish-models.pages.dev/abandoned-buildings/"
MODELS={"abandoned-diner":2928,"abandoned-storefront":5429,"derelict-warehouse":4785,"abandoned-gas-station":4127}
PINS={"abandoned-diner":"b0addb011a32620e9f3cde3fc5b8a489e1621648c98f414849eb9f1dffaefe39","abandoned-storefront":"c97225de7af6ec8fa53c0df3ce1c41cdc174fdd86416bcff78a15a09b18b95ae","derelict-warehouse":"3f05a1899f30bc4a36daa65deb9d375504c4ca71848bbdac39a387058c1e860e"}
target,report=map(pathlib.Path,sys.argv[1:])
target.mkdir(parents=True,exist_ok=True)
report.parent.mkdir(parents=True,exist_ok=True)
manifest=[]
for name,declared in MODELS.items():
    url=BASE+name+".glb"
    with urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Zombilander C2 asset review"}),timeout=60) as response:
        data=response.read(12*1024*1024+1)
        final_url=response.geturl()
    assert 20<=len(data)<=12*1024*1024,name
    magic,version,length=struct.unpack_from("<4sII",data)
    assert magic==b"glTF" and version==2 and length==len(data),name
    size,kind=struct.unpack_from("<I4s",data,12)
    assert kind==b"JSON" and 20+size<=len(data),name
    doc=json.loads(data[20:20+size])
    triangles=0
    for node in doc.get("nodes",[]):
        if "mesh" not in node:continue
        for primitive in doc["meshes"][node["mesh"]]["primitives"]:
            assert primitive.get("mode",4)==4,name
            count=doc["accessors"][primitive.get("indices",primitive["attributes"]["POSITION"])]["count"]
            assert count%3==0,name
            triangles+=count//3
    assert triangles==declared,(name,triangles,declared)
    for entry in doc.get("images",[])+doc.get("buffers",[]):
        assert "uri" not in entry or entry["uri"].startswith("data:"),name
    digest=hashlib.sha256(data).hexdigest()
    if name in PINS:assert digest==PINS[name],(name,'source changed')
    else:assert name=="abandoned-gas-station",name # R1 acquisition; pin after evidence
    credit=doc.get("asset",{}).get("copyright","")
    assert "vinish" in credit.lower(),(name,credit)
    (target/(name+".glb")).write_bytes(data)
    manifest.append({"name":name,"author":"vinish.dev","source":SOURCE,"download_url":final_url,"license":"https://creativecommons.org/licenses/by/4.0/","sha256":digest,"bytes":len(data),"triangles":triangles,"materials":len(doc.get("materials",[])),"textures":len(doc.get("textures",[])),"embedded_credit":credit})
    print("C2_SOURCE",json.dumps(manifest[-1]))
report.write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
