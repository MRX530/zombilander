"""Fetch verified CC0 GLB sources, validate container and exact Git blob SHA."""
import argparse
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
TEXTURE_URL = "https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/graveyard/Textures/colormap.png"
TEXTURE_HASH = "5f616287a29b18896273c484ffa1def7d20742ac"

def blob_hash(data):
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()

def validate(data, expected, allowed_external=()):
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
        if uri and not uri.startswith("data:") and uri not in allowed_external:
            raise ValueError("Model requires external file: " + uri)
    print("Meshes:", len(manifest["meshes"]), "Animations:", [a.get("name") for a in manifest.get("animations", [])])
    return manifest

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true", help="Check local files without downloading or writing")
    args = parser.parse_args()
    destination = ROOT / "assets/models"
    if not args.verify_only:
        destination.mkdir(parents=True, exist_ok=True)
    texture = destination / "Textures/colormap.png"
    if not args.verify_only:
        texture.parent.mkdir(parents=True, exist_ok=True)
    if texture.exists():
        tex = texture.read_bytes()
    elif args.verify_only:
        raise FileNotFoundError(texture)
    else:
        with urllib.request.urlopen(TEXTURE_URL, timeout=60) as response:
            tex = response.read(2_000_000)
    if blob_hash(tex) != TEXTURE_HASH or not tex.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("Unexpected texture bytes")
    if not args.verify_only:
        texture.write_bytes(tex)
    for name, (source, expected) in ASSETS.items():
        path = destination / f"{name}.glb"
        if path.exists():
            data = path.read_bytes()
        elif args.verify_only:
            raise FileNotFoundError(path)
        else:
            with urllib.request.urlopen(BASE + source, timeout=60) as response:
                data = response.read(30_000_000)
        validate(data, expected, ("Textures/colormap.png",) if name == "zombie" else ())
        if not args.verify_only:
            path.write_bytes(data)
        print("Verified:", path.name)

if __name__ == "__main__":
    main()
