"""Validate exported candidate GLBs before Godot import; do not activate them."""
import json, pathlib, struct, hashlib
root = pathlib.Path("assets/models/scene07_candidates")
files = sorted(root.glob("*.glb"))
assert len(files) == 2, [str(x) for x in files]
report = []
for path in files:
    data = path.read_bytes()
    magic, version, length, jlen, jtype = struct.unpack_from("<5I", data)
    assert magic == 0x46546C67 and version == 2 and length == len(data) and jtype == 0x4E4F534A
    doc = json.loads(data[20:20+jlen])
    assert doc.get("skins") and doc.get("meshes")
    clips = [a.get("name", "") for a in doc.get("animations", [])]
    for required in ["idle", "walk", "run", "slash", "thrust", "hit"]:
        assert any(required in n.lower() for n in clips), (path, required, clips)
    tris = sum(doc["accessors"][p["indices"]]["count"]//3 if "indices" in p else doc["accessors"][p["attributes"]["POSITION"]]["count"]//3 for m in doc["meshes"] for p in m["primitives"] if p.get("mode",4)==4)
    assert 1000 <= tris <= 100000, (path, tris)
    for item in doc.get("images", []) + doc.get("buffers", []):
        assert not item.get("uri") or item["uri"].startswith("data:"), (path, item.get("uri"))
    report.append({"name": path.name, "triangles": tris, "clips": clips, "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)})
print(json.dumps(report, indent=2))
pathlib.Path("build/scene07/models.json").write_text(json.dumps(report, indent=2))
