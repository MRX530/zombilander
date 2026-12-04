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

# Additional full trees, architecture and urban detail assets; exact original files.
EXTRA = {
    "nature_cc0/glTF/CommonTree_5.gltf": [
        "Stylized Nature MegaKit[Standard]/glTF/CommonTree_5.gltf",
        "6a45ffc5891e12218f2a867de1e47e51d88aaa9b"
    ],
    "nature_cc0/glTF/CommonTree_5.bin": [
        "Stylized Nature MegaKit[Standard]/glTF/CommonTree_5.bin",
        "63414192ffadc99e7c9450a9ced53f1fae93f576"
    ],
    "nature_cc0/glTF/Pine_5.gltf": [
        "Stylized Nature MegaKit[Standard]/glTF/Pine_5.gltf",
        "17af6cbeb3726fccaf4f188d48bd9230addc786d"
    ],
    "nature_cc0/glTF/Pine_5.bin": [
        "Stylized Nature MegaKit[Standard]/glTF/Pine_5.bin",
        "4e92f3224b9450b17f0443e99e4fd5e4fbc6a425"
    ],
    "nature_cc0/glTF/Bark_NormalTree_Normal.png": [
        "Stylized Nature MegaKit[Standard]/glTF/Bark_NormalTree_Normal.png",
        "4340b4ceb503c159f3971661c32837d62594c437"
    ],
    "nature_cc0/glTF/Bark_NormalTree.png": [
        "Stylized Nature MegaKit[Standard]/glTF/Bark_NormalTree.png",
        "5f4779bb5ac4b2ca0e4fde10fbe978618701f50a"
    ],
    "nature_cc0/glTF/Leaves_NormalTree_C.png": [
        "Stylized Nature MegaKit[Standard]/glTF/Leaves_NormalTree_C.png",
        "2be63afb03ebca66cedd7a10bb1ea1a39c41851d"
    ],
    "nature_cc0/glTF/Leaf_Pine_C.png": [
        "Stylized Nature MegaKit[Standard]/glTF/Leaf_Pine_C.png",
        "9d1e0ac888b48fcf8c9b93ddcbf4a55cbbf2b096"
    ],
    "scenery_cc0/village/License_Standard.txt": [
        "Medieval Village MegaKit[Standard]/License_Standard.txt",
        "442f8f4af6c1fc6bc21bee6387c14bad0945bf3b"
    ],
    "scenery_cc0/village/glTF/Prop_WoodenFence_Single.gltf": [
        "Medieval Village MegaKit[Standard]/glTF/Prop_WoodenFence_Single.gltf",
        "72f2b5e220aaba56b358b764fbf380bcdaedb70d"
    ],
    "scenery_cc0/village/glTF/Prop_WoodenFence_Single.bin": [
        "Medieval Village MegaKit[Standard]/glTF/Prop_WoodenFence_Single.bin",
        "596969ab7c6fe624b16223681fc932b5cdeed07e"
    ],
    "scenery_cc0/village/glTF/Prop_Crate.gltf": [
        "Medieval Village MegaKit[Standard]/glTF/Prop_Crate.gltf",
        "62855328b5c753874effd8e2296765a5f70a49c0"
    ],
    "scenery_cc0/village/glTF/Prop_Crate.bin": [
        "Medieval Village MegaKit[Standard]/glTF/Prop_Crate.bin",
        "80b658d26b0011313d729d6f27d6d78812790b64"
    ],
    "scenery_cc0/village/glTF/Roof_RoundTiles_6x6.gltf": [
        "Medieval Village MegaKit[Standard]/glTF/Roof_RoundTiles_6x6.gltf",
        "2aff0cc9ed34fbf008a87ea55561141aef08a29a"
    ],
    "scenery_cc0/village/glTF/Roof_RoundTiles_6x6.bin": [
        "Medieval Village MegaKit[Standard]/glTF/Roof_RoundTiles_6x6.bin",
        "2ddb4854c6d5bfd02f43ae7bdbb086aaa59c2c42"
    ],
    "scenery_cc0/village/glTF/Prop_Vine1.gltf": [
        "Medieval Village MegaKit[Standard]/glTF/Prop_Vine1.gltf",
        "c8a31ddbce14cf7c272697e5f4da301a98f88a0c"
    ],
    "scenery_cc0/village/glTF/Prop_Vine1.bin": [
        "Medieval Village MegaKit[Standard]/glTF/Prop_Vine1.bin",
        "b7737f593c9f2385d0d2f72632c02868caa1b79f"
    ],
    "scenery_cc0/village/glTF/T_WoodTrim_Normal.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_WoodTrim_Normal.png",
        "f959c6344604f28800497bb276f70043aee0fea2"
    ],
    "scenery_cc0/village/glTF/T_WoodTrim_BaseColor.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_WoodTrim_BaseColor.png",
        "3547da835b7b1aa89e27e98c68b1582bd203ef93"
    ],
    "scenery_cc0/village/glTF/T_WoodTrim_Roughness.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_WoodTrim_Roughness.png",
        "ce396e8c01df5bb1d7a584e46e696a9904223f41"
    ],
    "scenery_cc0/village/glTF/T_RoundTiles_Normal.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_RoundTiles_Normal.png",
        "abf6b84678b40f1bdbb5f557c73414d8568bfa15"
    ],
    "scenery_cc0/village/glTF/T_RoundTiles_BaseColor.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_RoundTiles_BaseColor.png",
        "1499f2b4d6eda2da8ca7512c342ed29632cf3d1e"
    ],
    "scenery_cc0/village/glTF/T_RoundTiles_Roughness.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_RoundTiles_Roughness.png",
        "625b67a09c51c5db00c8500bb473002d8fc82367"
    ],
    "scenery_cc0/village/glTF/T_VineLeaf_png.png": [
        "Medieval Village MegaKit[Standard]/glTF/T_VineLeaf_png.png",
        "64d615c88f6a8c7dfa5e4c1836f18713eaabe9a4"
    ],
    "scenery_cc0/urban/License.txt": [
        "Zombie Apocalypse Kit - March 2024/License.txt",
        "88540924712d81d4500171f782bba37962f42254"
    ],
    "scenery_cc0/urban/Environment/glTF/TrashBag_1.gltf": [
        "Zombie Apocalypse Kit - March 2024/Environment/glTF/TrashBag_1.gltf",
        "7e76bbcba9c3c74821e684fbdb946643e5937257"
    ],
    "scenery_cc0/urban/Environment/glTF/Pallet_Broken.gltf": [
        "Zombie Apocalypse Kit - March 2024/Environment/glTF/Pallet_Broken.gltf",
        "492926253ff436f304baccc75bd9bf2457f247f0"
    ],
    "scenery_cc0/urban/Environment/glTF/CinderBlock.gltf": [
        "Zombie Apocalypse Kit - March 2024/Environment/glTF/CinderBlock.gltf",
        "1cd0d323afa13a1b80fdbb849e9c0a2a8882255e"
    ],
    "scenery_cc0/urban/Environment/glTF/Wheels_Stack.gltf": [
        "Zombie Apocalypse Kit - March 2024/Environment/glTF/Wheels_Stack.gltf",
        "1eafe4a3516abb5b2df7bf798a41e94e8d83fd05"
    ]
}

def git_sha(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    files = {"nature_cc0/"+name: (PREFIX+name, expected) for name, expected in FILES.items()}
    files.update(EXTRA)
    for name, (source_path, expected) in files.items():
        path = ROOT.parent / name
        if path.is_file() and git_sha(path.read_bytes()) == expected:
            continue
        if args.verify_only:
            raise SystemExit(f"Missing or altered CC0 asset: {path}")
        url = SOURCE + urllib.parse.quote(source_path, safe="/")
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
    print(f"Verified {len(files)} files: Quaternius CC0 environment packs")

if __name__ == "__main__":
    main()
