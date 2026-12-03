"""Fetch pinned CC0 Furniture Kit 2.1 models and verify original hashes."""
import argparse
import hashlib
import json
import pathlib
import struct
import urllib.request
import time

ROOT = pathlib.Path(__file__).resolve().parents[1] / "assets/models/furniture_cc0"
SOURCE = "https://raw.githubusercontent.com/zees-games/game-zombie-zone/a9246bac91750db30351ee6093df7805bf96e0d6/assets/props/furniture/"
FILES = {
    "LICENSE-kenney-furniture-kit.txt": "c7eea9fcb6e64254708bc543ee75ae296315c798",
    "bedSingle.glb": "eb79d7ae7cb9a69dc8e27c5c37db72e6759ce0a0",
    "bookcaseOpen.glb": "9a0cce7691e94277f3409719e9e68c910c25aa2c",
    "bookcaseClosedDoors.glb": "3c80bf981b1018d91a3263a0b7554adc4fc1da5c",
    "kitchenFridge.glb": "936da186152577e3336f81e150fcc5eb2c2a7117",
    "kitchenCabinet.glb": "6292e587214afb9543734486db449c47a5e52730",
    "kitchenSink.glb": "58daf66a6e2ffdc16e24b886cbcd53f3a0973e5d",
    "kitchenStove.glb": "264166d92140a5b967f97ec3f5c23a7afcf742e1",
    "loungeSofa.glb": "7761b15cc9d53b9cd5e28d5a5dc5eaea72a648a7",
    "tableCoffee.glb": "945caf455a089fcdd2dbe909db6f78326b9b4cc3",
    "table.glb": "8add1baf8a97bd813524a441c947a9e1457f4b13",
    "chair.glb": "2d57af4fef2a32910e3af9283d1e45f177068d63",
    "desk.glb": "8ca187070cd666239ab1d93dda2e98105f7de776",
    "chairDesk.glb": "131101f3dbc72f41ca624ddd77ce53d8bafea9ed",
    "cardboardBoxClosed.glb": "923e2359c0bc07cf22285f351fc98dce563f66da",
    "cardboardBoxOpen.glb": "3ebbf0001f792f2ac79c6860a9cd5a159ede7169",
    "cabinetBedDrawer.glb": "3159b358756a150d874f82b0d06af0395554687e",
    "bathroomCabinet.glb": "67fbd79a71b3959f4350089ea84cbc8d6b7551ae",
    "rugRectangle.glb": "2ca3bb1a8a54f863d782c62d2bcc32bb15c9a733",
    "books.glb": "615aaa9632cf1b262c257f2cb7c208a6f199ab84",
    "computerScreen.glb": "c509093d35ee40bb6791dde9ad8e9de4bc3348dd"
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
        assert "bufferView" in image or uri.startswith("data:"), (path, image)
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
            raise SystemExit(f"Missing or modified CC0 furniture: {name}")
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
