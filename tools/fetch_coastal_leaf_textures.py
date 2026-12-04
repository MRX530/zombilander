from pathlib import Path
from PIL import Image, ImageOps
import urllib.request, hashlib
out=Path("botanical-assets")
out.mkdir(exist_ok=True)
sources={
 "leaf_diff.jpg":"https://dl.polyhaven.org/file/ph-assets/Models/jpg/4k/island_tree_02/island_tree_02_leaves_diff_4k.jpg",
 "leaf_alpha.png":"https://dl.polyhaven.org/file/ph-assets/Models/png/4k/island_tree_02/island_tree_02_leaves_alpha_4k.png",
 "palm_diff.jpg":"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/4k/palm_tree_bark/palm_tree_bark_diff_4k.jpg",
 "bark_diff.jpg":"https://dl.polyhaven.org/file/ph-assets/Models/jpg/4k/island_tree_02/island_tree_02_diff_4k.jpg"}
for name,url in sources.items():
 req=urllib.request.Request(url,headers={"User-Agent":"Zombilander asset preparation/1.0"})
 with urllib.request.urlopen(req,timeout=60) as r:
  data=r.read()
 (out/name).write_bytes(data)
 print(name,len(data),hashlib.sha256(data).hexdigest())
 im=Image.open(out/name)
 im.verify()
(out/"CREDITS.md").write_text("""# CC0 botanical source photographs
Island Tree 02 — Rico Cilliers (cleanup/processing), Rob Tuytel (scanning/processing).
https://polyhaven.com/a/island_tree_02
Palm Tree Bark — Dimitrios Savva (photography), Rico Cilliers (processing).
https://polyhaven.com/a/palm_tree_bark
License: CC0 1.0 Universal, https://polyhaven.com/license
""")
