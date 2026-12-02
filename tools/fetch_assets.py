"""Fetch verified CC0 GLB sources, validate container and exact Git blob SHA."""
import hashlib
import json
import pathlib
import struct
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
BASE = "https://raw.githubusercontent.com/Touhid-HZ/shooter-asset-library/1009454e3be1490de7e25a14191a3f3248b06a6d/"
ASSETS = {
    "survivor": ("assets/characters/q-toonshooter-u-worker-male.glb", "ca3f8a0b6d6a2a012d929c955985f8731506637e"),
    "zombie": ("assets/buildings/k-graveyard-character-zombie.glb", "2322c4976eac6e7bb3cf72ebaa0cce9eb56d4322"),
}
def validate(data, expected):
    if hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() != expected:
        raise ValueError("Unexpected model bytes")
    magic, version, length = struct.unpack_from("<4sII", data)
    if magic != b"glTF" or version != 2 or length != len(data):
        raise ValueError("Invalid GLB header")
    json_length, chunk = struct.unpack_from("<II", data, 12)
    if chunk != 0x4E4F534A:
        raise ValueError("Missing GLB JSON")
    manifest = json.loads(data[20:20 + json_length])
    if not manifest.get("meshes"):
        raise ValueError("Missing model meshes")
    for entry in manifest.get("images", []) + manifest.get("buffers", []):
        uri = entry.get("uri", "")
        if uri and not uri.startswith("data:"):
            raise ValueError("Model requires external file: " + uri)
    print("Meshes:", len(manifest["meshes"]), "Animations:", [a.get("name") for a in manifest.get("animations", [])])
    return manifest

def main():
    destination = ROOT / "assets/models"
    destination.mkdir(parents=True, exist_ok=True)
    for name, (source, expected) in ASSETS.items():
        path = destination / f"{name}.glb"
        if path.exists():
            data = path.read_bytes()
        else:
            with urllib.request.urlopen(BASE + source, timeout=60) as response:
                data = response.read(30_000_000)
        validate(data, expected)
        path.write_bytes(data)
        print("Verified:", path.name)

if __name__ == "__main__":
    main()
