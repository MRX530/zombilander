"""Fetch a single CC BY 4.0 review candidate, never silently accept HTML."""
import hashlib
import json
import pathlib
import struct
import sys
import urllib.request

SOURCE = "https://vinish.dev/free-3d-models/abandoned-buildings"
URL = "https://vinish-models.pages.dev/abandoned-buildings/boarded-up-house.glb"
LICENSE = "https://creativecommons.org/licenses/by/4.0/"
target, report = map(pathlib.Path, sys.argv[1:])
target.parent.mkdir(parents=True, exist_ok=True)
report.parent.mkdir(parents=True, exist_ok=True)
with urllib.request.urlopen(urllib.request.Request(URL, headers={"User-Agent": "Zombilander asset review"}), timeout=45) as response:
    data = response.read(12 * 1024 * 1024 + 1)
    final_url = response.geturl()
assert 20 <= len(data) <= 12 * 1024 * 1024, "Unexpected asset size"
magic, version, length = struct.unpack_from("<4sII", data)
assert magic == b"glTF" and version == 2 and length == len(data), "Not a complete GLB 2"
size, kind = struct.unpack_from("<I4s", data, 12)
assert kind == b"JSON" and 20 + size <= len(data)
doc = json.loads(data[20:20 + size])
accessors = doc["accessors"]
triangles = 0
for node in doc.get("nodes", []):
    if "mesh" not in node:
        continue
    for primitive in doc["meshes"][node["mesh"]]["primitives"]:
        assert primitive.get("mode", 4) == 4, "Unexpected topology"
        count = accessors[primitive.get("indices", primitive["attributes"]["POSITION"])]["count"]
        assert count % 3 == 0
        triangles += count // 3
assert triangles > 0
for item in doc.get("images", []) + doc.get("buffers", []):
    assert "uri" not in item or item["uri"].startswith("data:"), "External dependencies not allowed"
manifest = {"name": "Boarded-Up House", "author": "vinish.dev", "source": SOURCE,
            "requested_url": URL, "download_url": final_url, "license": LICENSE,
            "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data),
            "declared_triangles": 4857, "node_instanced_triangles": triangles,
            "materials": len(doc.get("materials", [])), "textures": len(doc.get("textures", [])),
            "images": len(doc.get("images", [])), "nodes": [n.get("name", "") for n in doc["nodes"]],
            "embedded_credit": doc.get("asset", {}).get("copyright", ""),
            "status": "candidate only; no artistic or interaction approval"}
assert manifest["sha256"] == "c04a10a5b1f8874353ce0d781a5c82ea9990568545e5f942c3e51f61b9977e8b", "Candidate source changed; review provenance before importing"
target.write_bytes(data)
report.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
print(json.dumps(manifest, indent=2))
