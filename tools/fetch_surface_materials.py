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
    "asphalt/roughness.jpg": "7e227d078927981493ecb2e1c217fd0fb0c317b3",
    "wood_planks/albedo.jpg": "6e657887a571a8b9c710802cbdfa8ca4f3799d98",
    "wood_planks/normal.jpg": "15ffdd7419b432e124e87ffe4469cd8bfbbcdbfa",
    "wood_planks/roughness.jpg": "e4b4b4d8bc89b7b6cca6afd2cb7cd6362efee8b6",
    "plaster_worn/albedo.jpg": "dceb26f6c244e88818020b82175fab309ed24302",
    "plaster_worn/normal.jpg": "4fe82c10d0b8a9d4f6d8b118ac52db3952b9ecc9",
    "plaster_worn/roughness.jpg": "25a4111b14c7fddfcd0ae09aa1fac3bc0cec14db",
    "brick/albedo.jpg": "2d24fbe3a7b078b351c4e9f1db5e8a204aecfd9e",
    "brick/normal.jpg": "c06dae345c52779fef00d9038a0a6773058facaf",
    "brick/roughness.jpg": "50b013f7c0a7922ddb76061f52c671b80502f1fa",
    "metal/albedo.jpg": "f69f917ce6fa11eca149226dd7db437f01292862",
    "metal/normal.jpg": "643dd17c85535086c016d38176dd22a20134ac61",
    "metal/roughness.jpg": "313dc9ee423e68cae228c6acec208de512678449"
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
