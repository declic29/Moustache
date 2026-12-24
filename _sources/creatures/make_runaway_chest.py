# _sources/creatures/make_runaway_chest.py — Coffre rigolo qui s'enfuit (planche du développeur,
# 23/12/2026) : 16 images (4 × 4) converties en pixel art à ×0,12 (environ 28 px de haut).
# 1re rangée : il trottine sur place (attente, avant d'être vu) ; rangées 2 à 4 : il court (avec ses
# petits nuages de poussière). Fond noir pur : retiré en partant des bords (cutout_black, comme les
# artefacts), sans reboucher le bas. Les images regardent vers la droite.
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_runaway_chest.py
# Sorties : assets/gfx/runaway_chest.png (une rangée, pieds en bas au centre) et
# data/creatures/runaway_chest_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
sys.path.insert(0, "_sources/artifacts")
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "_sources/creatures/runaway_chest_sheet.png"
SCALE = 0.12


def boxes(sheet):
    a = np.array(sheet.convert("RGB")).astype(int)
    m = a.max(2) > 24
    lab, _ = ndimage.label(ndimage.binary_dilation(m, iterations=4))
    bx = [(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in ndimage.find_objects(lab)
          if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 5000]
    bx.sort(key=lambda b: ((b[1] + b[3]) // 2 // 256, b[0]))
    assert len(bx) == 16, len(bx)
    return bx


if __name__ == "__main__":
    import make_grass as mg
    from make_artifacts import cutout_black
    sheet = Image.open(SRC)
    ims = []
    for b in boxes(sheet):
        cut = cutout_black(sheet, b, base_rows=0)
        ims.append(mg.convert(cut, {0: (0, 0, cut.width, cut.height)}, SCALE, 12,
                              [(250, 200, 50), (240, 240, 240), (150, 150, 170)])[0])
    cw = max(im.width for im in ims) + 2
    ch = max(im.height for im in ims) + 1
    out = Image.new("RGBA", (cw * len(ims), ch), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        out.paste(im, (i * cw + (cw - im.width) // 2, ch - im.height), im)
    out.save("assets/gfx/runaway_chest.png")
    with open("data/creatures/runaway_chest_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/runaway_chest_layout.lua — généré par _sources/creatures/make_runaway_chest.py : ne pas modifier.\n")
        f.write("return { cell_w = %d, cell_h = %d, frames = %d, idle = { 1, 4 }, run = { 5, 16 } }\n" % (cw, ch, len(ims)))
    print(out.size, cw, ch)
