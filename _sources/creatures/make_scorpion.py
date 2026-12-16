# _sources/creatures/make_scorpion.py — Scorpion (planche du développeur, 16/12/2026) : 6 rangées
# d'animation (repos, marche, course, attaque, blessé, mort), découpées et converties en pixel art à
# la même échelle. Les images regardent vers la gauche.
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_scorpion.py
# Sorties : assets/gfx/scorpion_jungle.png (une rangée par animation, cases de même taille, pattes en bas
# au centre) et data/creatures/scorpion_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "_sources/creatures/scorpion_sheet.png"
SCALE = 0.19           # un scorpion fait ~27 × 23 px (le chat : 34 px de haut)
ORDER = ["idle", "walk", "run", "attack", "hurt", "die"]


def frames(sheet):
    a = np.array(sheet)
    mask = a[..., 3] > 128
    mask[:, :150] = False                 # libellés à gauche
    mask[:45, 1380:] = False              # palette en haut à droite
    mask[960:, 1380:] = False             # « 16x16 px » en bas à droite
    lab, _ = ndimage.label(ndimage.binary_dilation(mask, iterations=3))
    boxes = [(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in ndimage.find_objects(lab)
             if s[0].stop - s[0].start > 50]
    rows = {}
    for b in boxes:
        rows.setdefault(b[1] // 150, []).append(b)
    out = []
    for k in sorted(rows):
        out.append(sorted(rows[k]))
    return out


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open(SRC).convert("RGBA")
    rows = frames(sheet)
    assert [len(r) for r in rows] == [8, 8, 8, 6, 4, 6], [len(r) for r in rows]
    conv = []
    for r in rows:
        ims = mg.convert(sheet, {i: b for i, b in enumerate(r)}, SCALE, 12, [(255, 238, 220)], outline=False)
        conv.append([ims[i] for i in range(len(r))])
    cw = max(im.width for row in conv for im in row) + 2
    ch = max(im.height for row in conv for im in row) + 1
    ncol = max(len(r) for r in conv)
    out = Image.new("RGBA", (cw * ncol, ch * len(conv)), (0, 0, 0, 0))
    for ri, row in enumerate(conv):
        for fi, im in enumerate(row):
            out.paste(im, (fi * cw + (cw - im.width) // 2, ri * ch + ch - im.height), im)
    out.save("assets/gfx/scorpion_jungle.png")
    with open("data/creatures/scorpion_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/scorpion_layout.lua — généré par _sources/creatures/make_scorpion.py : ne pas modifier.\n")
        f.write("return {\n  cell_w = %d, cell_h = %d,\n  rows = {\n" % (cw, ch))
        for ri, name in enumerate(ORDER):
            f.write("    %s = { row = %d, frames = %d },\n" % (name, ri, len(conv[ri])))
        f.write("  },\n}\n")
    print(out.size, cw, ch)
