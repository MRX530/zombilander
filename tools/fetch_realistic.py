"""Download selected CC0 Poly Haven glTF assets, 1K maps, verified by manifest.
No network at game runtime. The first acquisition records a SHA256 lock.
Subsequent runs use that lock, not mutable API responses.
"""
import argparse
import hashlib
import json
import pathlib
import re
import time
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1] / "assets/models/realistic_cc0"
ASSETS = ("covered_car", "street_lamp_01", "metal_trash_can", "wooden_table_02", "painted_wooden_chair_02")
AGENT = "Zombilander-asset-vendor/1.0 (+https://github.com/MRX530/zombilander)"
MAX_FILE = 20 * 1024 * 1024
MAX_TOTAL = 90 * 1024 * 1024

def request(url, limit):
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme != "https" or parsed.hostname not in ("api.polyhaven.com", "dl.polyhaven.org", "cdn.polyhaven.com"):
        raise ValueError(f"Unexpected asset host: {url}")
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": AGENT}), timeout=60) as response:
                data = response.read(limit + 1)
            if len(data) > limit:
                raise ValueError("Asset download exceeds budget")
            return data
        except Exception:
            if attempt == 2:
                raise
            time.sleep(2)

def relative(name):
    path = pathlib.PurePosixPath(name)
    if path.is_absolute() or ".." in path.parts or not path.parts or "\\" in name or ":" in name:
        raise ValueError(f"Unsafe glTF path: {name}")
    return path.as_posix()

def check_gltf(folder):
    doc = json.loads((folder / "model.gltf").read_text(encoding="utf-8"))
    if doc.get("asset", {}).get("version") != "2.0" or not doc.get("meshes"):
        raise ValueError("Not a glTF 2.0 mesh")
    for entry in doc.get("buffers", []) + doc.get("images", []):
        uri = entry.get("uri")
        if uri and not uri.startswith("data:"):
            if not (folder / relative(urllib.parse.unquote(uri))).is_file():
                raise ValueError(f"Missing glTF dependency: {uri}")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    ROOT.mkdir(parents=True, exist_ok=True)
    lock_path = ROOT / "manifest.json"
    if lock_path.exists():
        lock = json.loads(lock_path.read_text(encoding="utf-8"))
        if set(lock) != set(ASSETS):
            raise ValueError("Invalid asset manifest")
    else:
        if args.verify_only:
            raise SystemExit("Realistic asset lock missing")
        lock = {}
    total = 0
    for asset in ASSETS:
        folder = ROOT / asset
        folder.mkdir(parents=True, exist_ok=True)
        if asset not in lock:
            meta = json.loads(request("https://api.polyhaven.com/files/" + asset, 2 * 1024 * 1024))
            model = meta["gltf"]["1k"]["gltf"]
            files = {"model.gltf": model}
            files.update({relative(k): v for k, v in model.get("include", {}).items()})
            lock[asset] = {name: {"url": record["url"], "md5": record["md5"], "size": record["size"]} for name, record in files.items()}
        for name, entry in lock[asset].items():
            path = folder / relative(name)
            size = int(entry["size"])
            total += size
            if not 0 < size <= MAX_FILE or total > MAX_TOTAL or not re.fullmatch(r"[a-fA-F0-9]{32}",entry["md5"]):
                raise ValueError(f"Asset budget or manifest violation: {asset}/{name}")
            data = path.read_bytes() if path.is_file() else b""
            valid = len(data) == size and hashlib.md5(data).hexdigest() == entry["md5"].lower()
            if not valid:
                if args.verify_only:
                    raise ValueError(f"Missing or changed asset: {asset}/{name}")
                data = request(entry["url"], size)
                if len(data) != size or hashlib.md5(data).hexdigest() != entry["md5"].lower():
                    raise ValueError(f"Checksum mismatch: {asset}/{name}")
            sha = hashlib.sha256(data).hexdigest()
            if entry.get("sha256", sha) != sha:
                raise ValueError(f"SHA256 mismatch: {asset}/{name}")
            if args.verify_only and "sha256" not in entry:
                raise ValueError("Unsealed manifest")
            entry["sha256"] = sha
            if not valid:
                path.parent.mkdir(parents=True, exist_ok=True)
                temp = path.with_suffix(path.suffix + ".tmp")
                temp.write_bytes(data)
                temp.replace(path)
        check_gltf(folder)
    if not args.verify_only:
        temp = lock_path.with_suffix(".tmp")
        temp.write_text(json.dumps(lock, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        temp.replace(lock_path)
    print(f"Verified {len(ASSETS)} CC0 assets, {total / 1048576:.1f} MiB")

if __name__ == "__main__":
    main()
