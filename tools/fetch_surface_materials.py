"""Vendor CC0 1K photographic surfaces, pinned and verified before import."""
import argparse
import hashlib
import pathlib
import urllib.request
import time

ROOT = pathlib.Path(__file__).resolve().parents[1] / "assets/textures/terrain_cc0"
SOURCE = "https://raw.githubusercontent.com/zees-games/game-zombie-zone/a9246bac91750db30351ee6093df7805bf96e0d6/assets/surfaces/"
FILES = {
    "grass/albedo.jpg": "cac841558dd1438a574b597455bd32089ae1d3a4",
    "grass/normal.jpg": "0df2b124b2d5b98a9506ee075c556bd00f1f20e8",
    "grass/roughness.jpg": "ffb4593e856e366ca7ea466fb0aca704a28d276a",
    "ground/albedo.jpg": "f4a6445f9b8aa880e17c9a6bceeab3210ee7f574",
    "ground/normal.jpg": "5886313c3f374961269429cfbde082438fa1213f",
    "ground/roughness.jpg": "96127e4cfc180c576ed1b8d13aa47a31ad194698",
    "asphalt/albedo.jpg": "074d3af51370a72e31b35ab704758135c88e8bbb",
    "asphalt/normal.jpg": "bac1742124d5efd47be61d5d21a5e3620bd69f5d",
    "asphalt/roughness.jpg": "7e227d078927981493ecb2e1c217fd0fb0c317b3"
}

def digest(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    for name, expected in FILES.items():
        path = ROOT / name
        if path.is_file() and digest(path.read_bytes()) == expected:
            continue
        if args.verify_only:
            raise SystemExit(f"Missing or modified surface: {name}")
        for attempt in range(3):
            try:
                with urllib.request.urlopen(SOURCE + name, timeout=60) as response:
                    data = response.read(2*1024*1024+1)
                if digest(data) != expected:
                    raise ValueError(f"Wrong blob hash: {name}")
                path.parent.mkdir(parents=True, exist_ok=True)
                temp = path.with_suffix(path.suffix + ".tmp")
                temp.write_bytes(data)
                temp.replace(path)
                break
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(2)
    print(f"Verified {len(FILES)} CC0 photographic maps")

if __name__ == "__main__":
    main()
