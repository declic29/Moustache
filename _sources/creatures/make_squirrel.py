# _sources/creatures/make_squirrel.py — Écureuil rigolo qui danse (planche du développeur, 22/12/2026) :
# 20 images (5 colonnes × 4 rangées) converties en pixel art à ×0,115 (environ 28 px de haut, un peu plus
# petit que le chat), lues en boucle dans la salle au trésor de chaque labyrinthe.
# Les images se touchent parfois sur la planche : chaque case de la grille est recadrée sur le plus gros
# morceau qu'elle contient.
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_squirrel.py
# Sorties : assets/gfx/squirrel_dance.png (une rangée, pieds en bas au centre) et
# data/creatures/squirrel_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "_sources/creatures/squirrel_sheet.png"
SCALE = 0.115
COLS = [0, 345, 665, 975, 1262, 1536]
ROWS = [0, 266, 514, 770, 1024]


def frames(sheet):
    a = np.array(sheet)
    boxes = []
    for r in range(4):
        for c in range(5):
            x0, x1, y0, y1 = COLS[c], COLS[c + 1], ROWS[r], ROWS[r + 1]
            m = a[y0:y1, x0:x1, 3] > 40
            lab, n = ndimage.label(ndimage.binary_dilation(m, iterations=2))
            sizes = ndimage.sum(m, lab, range(1, n + 1))
            k = int(np.argmax(sizes)) + 1
            ys, xs = np.where(lab == k)
            boxes.append((x0 + xs.min(), y0 + ys.min(), x0 + xs.max() + 1, y0 + ys.max() + 1))
    return boxes


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open(SRC).convert("RGBA")
    boxes = frames(sheet)
    ims = mg.convert(sheet, {i: b for i, b in enumerate(boxes)}, SCALE, 12, [(250, 200, 40), (20, 20, 30)])
    ims = [ims[i] for i in range(len(boxes))]
    cw = max(im.width for im in ims) + 2
    ch = max(im.height for im in ims) + 1
    out = Image.new("RGBA", (cw * len(ims), ch), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        out.paste(im, (i * cw + (cw - im.width) // 2, ch - im.height), im)
    out.save("assets/gfx/squirrel_dance.png")
    with open("data/creatures/squirrel_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/squirrel_layout.lua — généré par _sources/creatures/make_squirrel.py : ne pas modifier.\n")
        f.write("return { cell_w = %d, cell_h = %d, frames = %d }\n" % (cw, ch, len(ims)))
    print(out.size, cw, ch)
