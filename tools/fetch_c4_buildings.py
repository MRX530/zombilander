"""Acquire ten licensed C4 candidates; validate original source bytes and record SHA256.
First acquisition is review-only; pin the resulting digests before production acceptance."""
import hashlib,json,pathlib,struct,sys,urllib.request,concurrent.futures
MODELS={
  "abandoned-school": {
    "category": "abandoned-buildings",
    "triangles": 12396
  },
  "abandoned-hospital": {
    "category": "abandoned-buildings",
    "triangles": 18821
  },
  "abandoned-motel": {
    "category": "abandoned-buildings",
    "triangles": 6618
  },
  "abandoned-factory": {
    "category": "abandoned-buildings",
    "triangles": 8512
  },
  "abandoned-apartment-block": {
    "category": "abandoned-buildings",
    "triangles": 13393
  },
  "collapsed-shack": {
    "category": "abandoned-buildings",
    "triangles": 1789
  },
  "modern-house": {
    "category": "houses",
    "triangles": 2227
  },
  "bungalow": {
    "category": "houses",
    "triangles": 3611
  },
  "stone-cottage": {
    "category": "houses",
    "triangles": 3511
  },
  "container-home": {
    "category": "houses",
    "triangles": 3627
  }
}
PINS={
  "abandoned-motel": "cb743d9ec93e0bcb4250ad891392b0cd3467dabc0f796d55c96fc07f54976476",
  "abandoned-factory": "bd5233b0598f6574a7c5b67ac472d6db0f7abb96f74caa8b714f0b6124a2ce25",
  "abandoned-hospital": "d59e4272fc64277e27ef586f1ff4c63aada65152916db9980ae21ed5678b917f",
  "collapsed-shack": "07f1459005cb6d6ae8ebe2fa4c882f28dfc90174fa45303b9f1603a4d025a044",
  "abandoned-apartment-block": "e4b08d36dcfbd04f609bc70f33c5faa4accdc128c5fe93bc5df53b153ecb0c61",
  "abandoned-school": "19247f515b1afadb138ab08f0a0ed1f4ae3f7e44972c33b7192537974c91781d",
  "modern-house": "16343a64fb6c0ff959eb67c95ceacd6dabc1f3ed37bfd432d3c24bfc2523373e",
  "bungalow": "17df8098e894f0af3b3be1e9977897dc9c4ecc62595cc9694b0ca4d9d960c584",
  "container-home": "89f7a875ca6fecad7490b7eb705c93b60cc09afac4b93809db3666eaaf4be284",
  "stone-cottage": "031179f8b43a8c679b9a24053ccac99c8a4047377ddf1eff0396408a417454f3"
}
target,report=map(pathlib.Path,sys.argv[1:])
target.mkdir(parents=True,exist_ok=True)
report.parent.mkdir(parents=True,exist_ok=True)
def acquire(entry):
    name,meta=entry
    category=meta["category"]
    host="models.vinish.dev" if category=="houses" else "vinish-models.pages.dev"
    url=f"https://{host}/{category}/{name}.glb"
    with urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Zombilander C4 asset review"}),timeout=90) as response:
        data=response.read(12*1024*1024+1)
        final=response.geturl()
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
    assert triangles==meta["triangles"],(name,triangles,meta["triangles"])
    for entry in doc.get("images",[])+doc.get("buffers",[]):
        assert "uri" not in entry or entry["uri"].startswith("data:"),name
    credit=doc.get("asset",{}).get("copyright","")
    assert "vinish" in credit.lower() and ("cc by" in credit.lower() or "creativecommons.org/licenses/by/" in credit.lower()),(name,credit)
    digest=hashlib.sha256(data).hexdigest()
    assert digest==PINS[name],(name,"source changed")
    (target/(name+".glb")).write_bytes(data)
    return {"name":name,"source":f"https://vinish.dev/free-3d-models/{category}","download_url":final,"license":"https://creativecommons.org/licenses/by/4.0/","sha256":digest,"bytes":len(data),"triangles":triangles,"materials":len(doc.get("materials",[])),"textures":len(doc.get("textures",[])),"embedded_credit":credit}
manifest=[]
failures=[]
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
    futures={pool.submit(acquire,entry):entry[0] for entry in MODELS.items()}
    for future in concurrent.futures.as_completed(futures):
        try:
            result=future.result()
            manifest.append(result)
            print("C4_SOURCE",json.dumps(result),flush=True)
        except Exception as exc:
            failures.append({"name":futures[future],"error":str(exc)})
            print("C4_SOURCE_FAIL",failures[-1],flush=True)
report.write_text(json.dumps({"models":sorted(manifest,key=lambda x:x["name"]),"failures":failures},indent=2)+"\n",encoding="utf-8")
sys.exit(1 if failures else 0)
