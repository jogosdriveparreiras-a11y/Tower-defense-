"""Reuse versioned original art and sound in the native Godot project."""
from pathlib import Path
import shutil
root=Path(__file__).resolve().parents[1]
dest=root/"godot/assets"
dest.mkdir(parents=True,exist_ok=True)
for name in ["portraits.webp","sprites.webp","zangoes.webp"]:
    source=root/"assets"/name
    if not source.is_file():raise SystemExit("Asset ausente: "+str(source))
    shutil.copy2(source,dest/name)
shutil.copy2(root/"mapa1.jpg",dest/"mapa1.jpg")
for name in ["fx","voices"]:
    source=root/"assets"/name
    if source.is_dir():shutil.copytree(source,dest/name,dirs_exist_ok=True)
