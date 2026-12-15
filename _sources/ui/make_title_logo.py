# _sources/ui/make_title_logo.py — Logo « Moustache et la Patte du Destin » (illustration du développeur,
# 15/12/2026) pour l'écran titre : trous transparents à l'intérieur du logo bouchés avec la pierre
# sombre voisine (le fond ne doit pas se voir au travers), réduit à 1200 px de large → assets/gfx/title_logo.png.
# Usage (depuis la racine du projet) : python3 _sources/ui/make_title_logo.py
import numpy as np
from PIL import Image
from scipy import ndimage

WIDTH = 1200

if __name__ == "__main__":
    im = Image.open("_sources/ui/title_logo_source.png").convert("RGBA")
    a = np.array(im)
    solid = a[..., 3] >= 128
    holes = ndimage.binary_fill_holes(solid) & ~solid
    n_holes = int(holes.sum())
    if n_holes:
        # couleur de chaque trou : la moyenne des pixels opaques qui le bordent
        lab, n = ndimage.label(holes)
        for i in range(1, n + 1):
            m = lab == i
            ring = ndimage.binary_dilation(m, iterations=3) & solid
            col = a[ring][:, :3].mean(axis=0) if ring.any() else np.array([70, 55, 60])
            a[m, :3] = col.astype(np.uint8)
            a[m, 3] = 255
    out = Image.fromarray(a, "RGBA")
    h = round(out.height * WIDTH / out.width)
    out.resize((WIDTH, h), Image.LANCZOS).save("assets/gfx/title_logo.png")
    print("trous bouchés :", n_holes, "px ; taille", (WIDTH, h))
