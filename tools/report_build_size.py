"""Report real build size separately from source assets. No file padding."""
import argparse
import json
from pathlib import Path

TARGET = 100_000_000
ROOT = Path(__file__).resolve().parents[1]

def files_in(directory):
    return sorted(p for p in directory.rglob("*") if p.is_file() and not p.is_symlink())

def sum_bytes(files):
    return sum(p.stat().st_size for p in files)

def report(build, platform):
    source = files_in(ROOT / "assets")
    payload = files_in(build)
    packs = [p for p in payload if p.suffix.lower() == ".pck"]
    packages = [p for p in payload if p.suffix.lower() in {".ipa", ".exe", ".apk", ".aab"}]
    return {
        "platform": platform,
        "target_bytes": TARGET,
        "source_assets_bytes": sum_bytes(source),
        "build_directory_bytes": sum_bytes(payload),
        "data_pack_bytes": sum_bytes(packs) if packs else None,
        "packages": [{"name": p.relative_to(build).as_posix(), "bytes": p.stat().st_size} for p in packages],
        "note": "Directory size includes engine/metadata; unsigned Xcode project is not an installed IPA. Embedded PCK is included in the EXE.",
        "largest_assets": [{"path": p.relative_to(ROOT).as_posix(), "bytes": p.stat().st_size} for p in sorted(source, key=lambda p: p.stat().st_size, reverse=True)[:15]],
    }

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--build", required=True, type=Path)
    parser.add_argument("--platform", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if not args.build.is_dir():
        parser.error("Build directory does not exist")
    result = report(args.build, args.platform)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))
