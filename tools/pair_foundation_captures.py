"""Pair exact original Godot captures from the approved C6 run and current run."""
import json
import shutil
import sys
from pathlib import Path

before, after = map(Path, sys.argv[1:])
assets = ["integration", "vinish_fuel", "vinish_diner", "vinish_storefront",
          "vinish_warehouse", "vinish_school", "vinish_hospital", "vinish_motel",
          "vinish_factory", "vinish_apartments", "vinish_shack", "vinish_modern",
          "vinish_bungalow", "vinish_cottage", "vinish_container"]
assets += ["campus-vinish_" + s for s in ("hospital", "school", "factory", "warehouse", "apartments")]
pairs = []
for asset in assets:
    images = ["day.png", "night.png"]
    if asset.startswith("campus-"):
        images += ["day-overview.png", "night-overview.png"]
    for name in images:
        a, b = before / asset / name, after / asset / name
        assert a.is_file() and b.is_file(), (asset, name, "missing comparison")
        target = after / "foundation-comparisons" / asset
        target.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(a, target / ("before-" + name))
        shutil.copyfile(b, target / ("after-" + name))
        pairs.append({"asset": asset, "view": name})
(after / "foundation-comparisons" / "manifest.json").write_text(json.dumps(
    {"baseline_run": 47569485512, "pairs": pairs}, indent=2))
print("C6_COMPARISONS", len(pairs), "real before/after pairs")
