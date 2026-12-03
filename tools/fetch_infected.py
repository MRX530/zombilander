"""Vendor licensed, optimized humanoid infected from a pinned public source."""
import argparse
import hashlib
import json
import pathlib
import struct
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1] / "assets/models/infected_ccby"
SOURCE = "https://raw.githubusercontent.com/zees-games/game-zombie-zone/a9246bac91750db30351ee6093df7805bf96e0d6/assets/zombies/"
FILES = {
    "zombie_gent.glb": "9697e58643b8841aaffde047e6af2e017edc233c",
    "gent_albedo.png": "168a68b5ebf9fd21d2eacf9d0ae226187ea2c4c3",
    "gent_normal.png": "0b5c772360d604e4d8135c84291dee4d167ccff6",
    "zombie_cop.glb": "dce4aa823bfe7df34c847e76f6e220991237f7f4",
    "cop_albedo.png": "b0b5ec13c1ac25db119c526244a82df0448aa170",
    "cop_normal.png": "58543da2d732cadbae9a6290d17eeee42abf9196",
    "zombie_punk.glb": "b159ae2f36748ed90d4dcc1ef070f16ca3e432d3",
    "punk_albedo.png": "a214ce72b3a12930e6f8825f0046d78d3abb0554",
    "punk_normal.png": "7abf19ba4cc308c17eaaa189955cd5d0603a2a93",
    "zombie_convict.glb": "e2e17827df5b7033730d8c102a953bda52e4dba7",
    "convict_albedo.png": "51392b517b6293994df1683c8ba14219984bbb1c",
    "convict_normal.png": "4872f7430d37a87b420c8c34673a27faac5ff3f0"
}

def digest(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()

def verify_model(path):
    data = path.read_bytes()
    magic, version, size, length, chunk = struct.unpack_from("<5I", data)
    assert magic == 0x46546C67 and version == 2 and size == len(data) and chunk == 0x4E4F534A, path
    doc = json.loads(data[20:20+length])
    names = {a["name"].lower() for a in doc.get("animations", [])}
    assert {"idle", "walk", "run", "attack", "hit", "death"} <= names, (path, names)
    assert doc.get("skins"), path
    triangles = sum(doc["accessors"][p["indices"]]["count"]//3 for mesh in doc["meshes"] for p in mesh["primitives"])
    assert 0 < triangles <= 15000, (path, triangles)
    for image in doc.get("images", []):
        if "uri" in image:
            assert (path.parent / image["uri"]).is_file(), (path, image)
    print(f"{path.name}: {triangles} triangles, {len(names)} clips, skin verified")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    ROOT.mkdir(parents=True, exist_ok=True)
    for name, expected in FILES.items():
        path = ROOT / name
        if path.is_file() and digest(path.read_bytes()) == expected:
            continue
        if args.verify_only:
            raise SystemExit(f"Missing or changed infected asset: {name}")
        with urllib.request.urlopen(SOURCE + name, timeout=60) as response:
            data = response.read(8*1024*1024+1)
        if digest(data) != expected:
            raise ValueError(f"Checksum mismatch: {name}")
        temp = path.with_suffix(path.suffix+".tmp")
        temp.write_bytes(data)
        temp.replace(path)
    for name in FILES:
        if name.endswith(".glb"):
            verify_model(ROOT / name)

if __name__ == "__main__":
    main()
