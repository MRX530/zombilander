"""Bundle pinned CC0 glTF assets; verify exact bytes and embedded dependencies."""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.parse import quote
from urllib.request import urlopen
DEST = Path(__file__).resolve().parents[1] / "assets/models/apocalypse"
BASE = "https://raw.githubusercontent.com/agentkaerf/FreeModels/db3df04d1e4714298a09510b26fb6de6645138a2/"
PREFIX = "Zombie Apocalypse Kit - March 2024/"
FILES = {
    "matt": ("Characters/glTF/Characters_Matt_SingleWeapon.gltf", "415fc8ef3611a5b5eaff52c73e5c0c75c7b8a7b8"),
    "lis": ("Characters/glTF/Characters_Lis_SingleWeapon.gltf", "50282478d4a0ab69a1e12e78a2697aae8f186ded"),
    "sam": ("Characters/glTF/Characters_Sam_SingleWeapon.gltf", "5663d3256cbe3135fe427c8f120bd98c3ac59a27"),
    "shaun": ("Characters/glTF/Characters_Shaun_SingleWeapon.gltf", "be5ae28be0a86e409d08277563ddef84dd58a90f"),
    "walker": ("Characters/glTF/Zombie_Basic.gltf", "5c108264ed01bc5bf9edad604c5e172694fda9a7"),
    "heavy": ("Characters/glTF/Zombie_Chubby.gltf", "988f9f086d7ee55f5bca70a21a9ca52761225ae0"),
    "mutant": ("Characters/glTF/Zombie_Arm.gltf", "4c6030b200970ef531d9ffa731cea71a2fdaa0d5"),
    "axe": ("Weapons/glTF/Axe.gltf", "56578050e8efaa8eb44d5777631dada8c91856aa"),
    "bat": ("Weapons/glTF/WoodenBat_Barbed.gltf", "4a74bfdcac67beb8e7c9beea1961a8ebfbd783cd"),
    "knife": ("Weapons/glTF/Knife.gltf", "619d3c444774adc0832bf73e601200aa8de1762f"),
    "spear": ("Weapons/glTF/Spear.gltf", "04275eaac0e4e7e99e484fa1c09d2deeadcd7c76"),
    "pickup": ("Vehicles/glTF/Vehicle_Pickup.gltf", "d2c5155084b4c00aab386e91cb7095c945d5623e"),
    "sports": ("Vehicles/glTF/Vehicle_Sports.gltf", "db77daad7975accc8d8941afcd16c487fe79a165"),
    "truck": ("Vehicles/glTF/Vehicle_Truck.gltf", "b4fe24a42affa50e59cd7ef506404caeb66ba96f"),
}
def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    if not args.verify_only:
        DEST.mkdir(parents=True, exist_ok=True)
    for name, (path, expected) in FILES.items():
        target = DEST / (name + ".gltf")
        if target.exists():
            data = target.read_bytes()
        elif args.verify_only:
            raise FileNotFoundError(target)
        else:
            with urlopen(BASE + quote(PREFIX + path), timeout=60) as response:
                data = response.read(10_000_000)
        if hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() != expected:
            raise ValueError("Unexpected bytes: " + name)
        obj = json.loads(data)
        if not obj.get("meshes"):
            raise ValueError("Missing meshes: " + name)
        for part in obj.get("images", []) + obj.get("buffers", []):
            if part.get("uri") and not part["uri"].startswith("data:"):
                raise ValueError("External dependency: " + name)
        if name in {"matt","lis","sam","shaun","walker","heavy","mutant"} and (not obj.get("skins") or not obj.get("animations")):
            raise ValueError("Missing rig or animations: " + name)
        if not args.verify_only:
            target.write_bytes(data)
        print(name, len(data), [a.get("name") for a in obj.get("animations", [])])
if __name__ == "__main__":
    main()
