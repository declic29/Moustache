# _sources/worldmap/make_temple_entrance.py — Entrée de temple posée sur la carte du Souterrain
# (image du développeur, 17/12/2026). Usage (depuis la racine du projet) :
#   python3 _sources/worldmap/make_temple_entrance.py
# Recadre sur les pixels opaques (le fond transparent contient un léger bruit), réduit à 320 px de large
# (affichée à environ 11 % de la largeur de la carte : assez pour un grand écran de téléphone) et nettoie
# les bords à demi transparents.
from PIL import Image
import numpy as np

src = Image.open("_sources/worldmap/temple_entrance_souterrain_original.png").convert("RGBA")
a = np.asarray(src)[:, :, 3]
ys, xs = np.nonzero(a > 128)
im = src.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
W = 320
im = im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)
arr = np.asarray(im).copy()
arr[:, :, 3] = np.where(arr[:, :, 3] < 40, 0, arr[:, :, 3])
Image.fromarray(arr, "RGBA").save("assets/gfx/temple_entrance_souterrain.png")
print("entrée", im.size)
