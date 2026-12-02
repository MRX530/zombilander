"""Fetch the FREE CC0 standard assets only, from a pinned public mirror."""
import argparse
import hashlib
import pathlib
import urllib.parse
import urllib.request
import time

ROOT = pathlib.Path(__file__).resolve().parents[1] / "assets/models/nature_cc0"
SOURCE = "https://raw.githubusercontent.com/agentkaerf/FreeModels/db3df04d1e4714298a09510b26fb6de6645138a2/"
PREFIX = "Stylized Nature MegaKit[Standard]/"
FILES = {
    "License_Standard.txt": "d0fefddda140cd5892813f0387d038c78bc7af1a",
    "glTF/Bush_Common.bin": "c594b0091a4644b0236e287cf43cb1c94a8825c7",
    "glTF/Bush_Common.gltf": "46023123dbdfe3e0b47f4e9408c070ffa79f3f3d",
    "glTF/Fern_1.bin": "8712382dcdcf5a335e0bba000060acf285e918a0",
    "glTF/Fern_1.gltf": "2be91c742acf0c19f6b5a5195ac5070e9dbd56b2",
    "glTF/Grass.png": "b401c27a22716d76e28a5c29a08c67ded76f437c",
    "glTF/Grass_Common_Short.bin": "82f7730d7cad83a4ebdeab3810d18ea2c0b0f8a8",
    "glTF/Grass_Common_Short.gltf": "ae463641600b0da02b8ced864e79e33a84138e60",
    "glTF/Grass_Wispy_Short.bin": "bb62b3768f54b700c1334980aa57c5543f447c56",
    "glTF/Grass_Wispy_Short.gltf": "9e73049370b967ee6bba43fa5c60be6bfead9a0f",
    "glTF/Leaves.png": "e2bd85a2af2d72434f1417bd401b73f86e7b4e7c",
    "glTF/Leaves_TwistedTree_C.png": "3897e2f090e5ebc305caba3f4ea7a3f8497ed090",
    "glTF/Rock_Medium_1.bin": "3b8d132a71b30b62787e206ee6b517097370267a",
    "glTF/Rock_Medium_1.gltf": "9771563167e576958cfd3815aaf30503dea3435a",
    "glTF/Rocks_Diffuse.png": "fff5ca5c5df17ac2b1166ff14ffbd26306558d2d"
}

def git_sha(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    for name, expected in FILES.items():
        path = ROOT / name
        if path.is_file() and git_sha(path.read_bytes()) == expected:
            continue
        if args.verify_only:
            raise SystemExit(f"Missing or altered CC0 asset: {path}")
        url = SOURCE + urllib.parse.quote(PREFIX + name, safe="/")
        for attempt in range(3):
            try:
                with urllib.request.urlopen(url, timeout=60) as response:
                    data = response.read(8 * 1024 * 1024 + 1)
                if git_sha(data) != expected:
                    raise ValueError(f"Asset checksum mismatch: {name}")
                path.parent.mkdir(parents=True, exist_ok=True)
                tmp = path.with_suffix(path.suffix + ".tmp")
                tmp.write_bytes(data)
                tmp.replace(path)
                break
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(2)
    print(f"Verified {len(FILES)} files: Quaternius free standard CC0 pack")

if __name__ == "__main__":
    main()
