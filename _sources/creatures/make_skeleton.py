# _sources/creatures/make_skeleton.py — Squelette, monstre des donjons du Souterrain (planche du
# développeur, 17/12/2026), converti en pixel art à l'échelle du chat (×0,18 : environ 30 px de haut).
# Rangées de la planche : 1 demi-tour (face → dos), 2 marche (de face puis de profil, puis de dos),
# 3 coup de poing, 4 choc, 5 étourdi (étoiles), 6 effondrement. Les vues de profil regardent à droite.
# On garde : repos (2 premières vues de face), marche (vues de profil 2 à 6 de la rangée 2), coup de
# poing (vues 3 à 8 de la rangée 3), choc, étourdi et effondrement. Les traits d'effet séparés du
# squelette sont écartés.
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_skeleton.py
# Sorties : assets/gfx/skeleton_souterrain.png (une rangée par animation, pieds en bas au centre) et
# data/creatures/skeleton_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "_sources/creatures/skeleton_sheet.png"
SCALE = 0.18
KEEP = {  # animation : (rangée de la planche, vues gardées, numérotées à partir de 1)
    "idle": (0, [1, 2]),
    "walk": (1, [2, 3, 4, 5, 6]),
    "attack": (2, [3, 4, 5, 6, 7, 8]),
    "hurt": (3, [1, 2, 3, 4, 5]),
    "dizzy": (4, [1, 2, 3, 4]),
    "die": (5, [1, 2, 3, 4, 5, 6, 7]),
}
ORDER = ["idle", "walk", "attack", "hurt", "dizzy", "die"]


def frames(sheet):
    a = np.array(sheet)
    mask = (a[..., 3] > 128) & (a[..., :3].min(axis=2) < 235)
    lab, _ = ndimage.label(ndimage.binary_dilation(mask, iterations=4))
    boxes = [(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in ndimage.find_objects(lab)
             if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 6000]  # sans les traits d'effet
    rows = {}
    for b in boxes:
        rows.setdefault(min(5, int((b[1] + b[3]) / 2 // 170)), []).append(b)
    return [sorted(rows[k]) for k in sorted(rows)]


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open(SRC).convert("RGBA")
    rows = frames(sheet)
    assert [len(r) for r in rows] == [8, 10, 8, 5, 4, 7], [len(r) for r in rows]
    conv = {}
    for name in ORDER:
        ri, keep = KEEP[name]
        boxes = {i: rows[ri][i - 1] for i in keep}
        ims = mg.convert(sheet, boxes, SCALE, 12, [(255, 220, 40), (255, 250, 200)], outline=False)
        conv[name] = [ims[i] for i in keep]
    allims = [im for n in ORDER for im in conv[n]]
    cw = max(im.width for im in allims) + 2
    ch = max(im.height for im in allims) + 1
    ncol = max(len(conv[n]) for n in ORDER)
    out = Image.new("RGBA", (cw * ncol, ch * len(ORDER)), (0, 0, 0, 0))
    for ri, name in enumerate(ORDER):
        for fi, im in enumerate(conv[name]):
            out.paste(im, (fi * cw + (cw - im.width) // 2, ri * ch + ch - im.height), im)
    out.save("assets/gfx/skeleton_souterrain.png")
    with open("data/creatures/skeleton_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/skeleton_layout.lua — généré par _sources/creatures/make_skeleton.py : ne pas modifier.\n")
        f.write("return {\n  cell_w = %d, cell_h = %d,\n  rows = {\n" % (cw, ch))
        for ri, name in enumerate(ORDER):
            f.write("    %s = { row = %d, frames = %d },\n" % (name, ri, len(conv[name])))
        f.write("  },\n}\n")
    print(out.size, cw, ch)
