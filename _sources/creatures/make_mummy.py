# _sources/creatures/make_mummy.py — Momie, monstre des temples d'Égypte (planche du développeur
# « Planche de sprites : animations de momie cartoon », 21/12/2026), convertie en pixel art à l'échelle
# du chat (×0,18 : environ 30 px de haut), comme le squelette du Souterrain.
# La planche n'a pas de vraie transparence : le damier gris et blanc est dessiné. On le retire (gris
# clairs neutres), on bouche les trous à l'intérieur de la momie, et on écarte les étiquettes à gauche.
# Rangées : 1 repos (8), 2 marche (8), 3 course (8), 4 saut (8, pas repris), 5 attaque (7), 6 mort (7).
# Les vues regardent vers la droite.
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_mummy.py
# Sorties : assets/gfx/mummy_egypte.png (une rangée par animation, pieds en bas au centre) et
# data/creatures/mummy_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "_sources/creatures/mummy_sheet.png"
SCALE = 0.18
LABELS_W = 122  # étiquettes « Idle », « Marche »… à gauche
KEEP = {  # animation : rangée de la planche (à partir de 0)
    "idle": 0, "walk": 1, "run": 2, "attack": 4, "die": 5,
}
ORDER = ["idle", "walk", "run", "attack", "die"]


def cut_out(path):
    """Planche RGBA : damier retiré, trous intérieurs bouchés ; et les cadres des images par rangée."""
    rgb = np.array(Image.open(path).convert("RGB"))
    a = rgb.astype(int)
    bg = (a.max(2) - a.min(2) < 12) & (a.min(2) > 150)
    m = ~bg
    m[:, :LABELS_W] = False
    m = ndimage.binary_opening(m, iterations=1)
    lab, n = ndimage.label(ndimage.binary_dilation(m, iterations=3))
    alpha = np.zeros(m.shape, bool)
    rows = {}
    for i, s in enumerate(ndimage.find_objects(lab)):
        h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
        if h * w <= 4000:
            continue
        part = (lab[s] == i + 1) & m[s]
        alpha[s] |= ndimage.binary_fill_holes(part)
        b = (s[1].start, s[0].start, s[1].stop, s[0].stop)
        rows.setdefault((b[1] + b[3]) // 2 // 170, []).append(b)
    out = np.dstack([rgb, (alpha * 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA"), [sorted(rows[k]) for k in sorted(rows)]


if __name__ == "__main__":
    import make_grass as mg
    sheet, rows = cut_out(SRC)
    assert [len(r) for r in rows] == [8, 8, 8, 8, 7, 7], [len(r) for r in rows]
    conv = {}
    for name in ORDER:
        boxes = {i: b for i, b in enumerate(rows[KEEP[name]])}
        ims = mg.convert(sheet, boxes, SCALE, 12, [(250, 220, 40), (60, 40, 30)])
        conv[name] = [ims[i] for i in range(len(boxes))]
    allims = [im for n in ORDER for im in conv[n]]
    cw = max(im.width for im in allims) + 2
    ch = max(im.height for im in allims) + 1
    ncol = max(len(conv[n]) for n in ORDER)
    out = Image.new("RGBA", (cw * ncol, ch * len(ORDER)), (0, 0, 0, 0))
    for ri, name in enumerate(ORDER):
        for fi, im in enumerate(conv[name]):
            out.paste(im, (fi * cw + (cw - im.width) // 2, ri * ch + ch - im.height), im)
    out.save("assets/gfx/mummy_egypte.png")
    with open("data/creatures/mummy_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/mummy_layout.lua — généré par _sources/creatures/make_mummy.py : ne pas modifier.\n")
        f.write("return {\n  cell_w = %d, cell_h = %d,\n  rows = {\n" % (cw, ch))
        for ri, name in enumerate(ORDER):
            f.write("    %s = { row = %d, frames = %d },\n" % (name, ri, len(conv[name])))
        f.write("  },\n}\n")
    print(out.size, cw, ch)
