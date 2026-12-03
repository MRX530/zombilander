"""Fetch pinned CC0 Car Kit 3.1 models. Check integrity and glTF structure."""
import argparse
import hashlib
import json
import pathlib
import struct
import urllib.request
import time

ROOT = pathlib.Path(__file__).resolve().parents[1] / "assets/models/vehicles_cc0"
SOURCE = "https://raw.githubusercontent.com/zees-games/game-zombie-zone/a9246bac91750db30351ee6093df7805bf96e0d6/assets/props/cars/"
FILES = {
    "Textures/colormap.png": "5c4b1857dafd7abd1ca9836285f1bd589f75ccb0",
    "LICENSE-kenney.txt": "992c1c5b94978c4e1493dd4dcfab7c7ed09eaba0",
    "truck.glb": "c0be5b33cfdc3d7b0c3192b745324394403f13a0",
    "sedan.glb": "6bc9f1e3f9f30e51307c3454ff00cbbbb0d79d49",
    "delivery.glb": "cda0403646891f88e60ee50c87ef0db373ba2d2c",
    "debris-bumper.glb": "0fc70f29b45db13d8df1e87db2074c5200f40c61",
    "debris-door.glb": "d8885347be817db266ee973d9e91af3981dce477",
    "debris-tire.glb": "e6b9ce16f22d5a5c5b59191567e63781596d133f"
}

def digest(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()

def verify_model(path):
    data = path.read_bytes()
    magic, version, size, length, chunk = struct.unpack_from("<5I", data)
    assert magic == 0x46546C67 and version == 2 and size == len(data) and chunk == 0x4E4F534A, path
    doc = json.loads(data[20:20+length])
    triangles = 0
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            assert primitive.get("mode", 4) == 4
            triangles += doc["accessors"][primitive.get("indices", primitive["attributes"]["POSITION"])]["count"] // 3
    assert 0 < triangles <= 25000, (path, triangles)
    for image in doc.get("images", []):
        uri = image.get("uri", "")
        assert "bufferView" in image or uri.startswith("data:") or (uri == "Textures/colormap.png" and (path.parent / uri).is_file()), (path, image)
    print(f"{path.name}: {triangles} triangles")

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
            raise SystemExit(f"Missing or modified CC0 vehicle: {name}")
        for attempt in range(3):
            try:
                with urllib.request.urlopen(SOURCE + name, timeout=60) as response:
                    data = response.read(4*1024*1024+1)
                if digest(data) != expected:
                    raise ValueError(f"Hash mismatch: {name}")
                path.parent.mkdir(parents=True, exist_ok=True)
                tmp = path.with_suffix(path.suffix+".tmp")
                tmp.write_bytes(data)
                tmp.replace(path)
                break
            except Exception:
                if attempt == 2: raise
                time.sleep(2)
    for name in FILES:
        if name.endswith(".glb"): verify_model(ROOT / name)

if __name__ == "__main__":
    main()
