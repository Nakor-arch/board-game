#!/usr/bin/env python3
"""Allège, dans une COPIE du projet Godot (jamais dans les sources), les ressources lourdes pour la version web :
textures des modèles 3D (assets/models/*_Image_N.png) réduites à 1024 px, illustrations de cartes à 640 px de large.
Usage : lighten-assets.py <dossier du projet copié>"""
import sys
from pathlib import Path
from PIL import Image

root = Path(sys.argv[1])
MODEL_MAX = 1024
CARD_W = 640
saved = 0


def shrink(path: Path, max_side: int = 0, width: int = 0, **save_args) -> None:
    global saved
    before = path.stat().st_size
    im = Image.open(path)
    w, h = im.size
    if width and w > width:
        k = width / w
    elif max_side and max(w, h) > max_side:
        k = max_side / max(w, h)
    else:
        return
    im = im.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    im.save(path, **save_args)
    saved += before - path.stat().st_size


for p in sorted((root / "assets/models").glob("*.png")):   # textures des modèles (extraites d'un glTF ou livrées à côté d'un FBX)
    shrink(p, max_side=MODEL_MAX, optimize=True)
for p in sorted((root / "assets/art/cards").glob("*.webp")):
    shrink(p, width=CARD_W, quality=80)
print("Ressources allégées : %.1f Mo économisés avant import" % (saved / 1048576))
