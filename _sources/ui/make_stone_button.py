# _sources/ui/make_stone_button.py — Bouton « pierre orange » (14/12/2026) : la 1re case du panneau de
# pause (illustration du développeur, _sources/ui/pause_panel_source.png), détourée avec son contour sombre,
# réduite ×0,25 comme le panneau → assets/gfx/stone_button.png. Utilisé par les boutons de l'écran titre
# (src/ui/stone_button.lua) : bouts gauche et droit fixes, milieu étiré selon la largeur.
# Usage (depuis la racine du projet) : python3 _sources/ui/make_stone_button.py
import numpy as np
from PIL import Image
from scipy import ndimage

SCALE = 0.25

if __name__ == "__main__":
    src = Image.open("_sources/ui/pause_panel_source.png").convert("RGBA")
    s = np.array(src).astype(int)
    r, g, b = s[..., 0], s[..., 1], s[..., 2]
    orange = (r > 215) & (g > 140) & (g < 205) & (b < 120) & (s[..., 3] > 200)
    lab, n = ndimage.label(ndimage.binary_opening(orange, iterations=3))
    objs = ndimage.find_objects(lab)
    slots = sorted([i for i, sl in enumerate(objs) if sl[1].stop - sl[1].start > 400 and sl[0].stop - sl[0].start > 60],
                   key=lambda i: objs[i][0].start)
    first = slots[0] + 1
    sl = objs[first - 1]
    m = 24
    y0, y1 = sl[0].start - m, sl[0].stop + m
    x0, x1 = sl[1].start - m, sl[1].stop + m
    region = s[y0:y1, x0:x1]
    lum = region[..., :3].mean(axis=2)
    # tout ce qui est enfermé par le contour sombre de la case (contour compris)
    dark = ndimage.binary_closing(lum < 85, iterations=2)
    filled = ndimage.binary_fill_holes(dark)
    lab2, _ = ndimage.label(filled)
    keep = lab2 == lab2[(y1 - y0) // 2, (x1 - x0) // 2]
    ys, xs = np.nonzero(keep)
    crop = region[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
    crop[..., 3] = np.where(keep[ys.min():ys.max() + 1, xs.min():xs.max() + 1], 255, 0)
    im = Image.fromarray(crop.astype(np.uint8), "RGBA")
    w, h = round(im.width * SCALE), round(im.height * SCALE)
    small = np.array(im.resize((w, h), Image.BOX))
    alpha = small[..., 3] >= 128
    rgb = Image.fromarray(small[..., :3]).quantize(colors=24, method=Image.Quantize.MEDIANCUT).convert("RGB")
    out = np.dstack([np.array(rgb), np.where(alpha, 255, 0)]).astype(np.uint8)
    Image.fromarray(out, "RGBA").save("assets/gfx/stone_button.png")
    print((w, h))
