# _sources/creatures/make_spider.py — Araignée violette, 2e monstre des donjons du Souterrain (planche du
# développeur, 18/12/2026), convertie en pixel art à l'échelle du chat (×0,17 : environ 24 px de haut).
# Rangées de la planche : 1 de face (repos), 2 marche vers la droite, 3 marche vers la gauche, 4 de dos,
# 5 bond (attaque), 6 assommée puis à plat. Le fond est un damier gris clair peint dans l'image : la
# silhouette est retrouvée à la couleur (pixels sombres ou colorés), puis l'intérieur est rebouché (les
# gros yeux blancs restent) ; les traits d'effet séparés sont écartés. Une pupille sombre est remise au
# milieu de chaque œil (perdue à la réduction).
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_spider.py
# Sorties : assets/gfx/spider_souterrain.png (une rangée par animation, pieds en bas au centre) et
# data/creatures/spider_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "_sources/creatures/spider_sheet.png"
SCALE = 0.17
ROWS = ["idle", "walk_right", "walk_left", "back", "pounce", "die"]


def cut_sheet():
    a = np.array(Image.open(SRC).convert("RGBA"))
    rgb = a[..., :3].astype(int)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    lum = rgb.mean(axis=2)
    m = (sat > 28) | (lum < 150)
    m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=2))
    a[..., 3] = np.where(m, 255, 0)
    return Image.fromarray(a, "RGBA"), m


def pupils(im):
    """Les pupilles disparaissent à la réduction : une pupille sombre au milieu de chaque œil blanc."""
    a = np.array(im)
    white = (a[..., 3] > 0) & (a[..., :3].min(axis=2) > 205)
    lab, n = ndimage.label(white)
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lab == k)
        if len(xs) < 3:
            continue
        cy = int(round(ys.mean() + 0.3))
        w = xs.max() - xs.min() + 1
        # deux yeux collés (vue de face) : une tache large → deux pupilles
        cols = [int(round(xs.min() + w * 0.28)), int(round(xs.max() - w * 0.28))] if w >= 6 else [int(round(xs.mean()))]
        for cx in cols:
            a[cy, cx, :3] = (24, 14, 30)
            if len(xs) >= 8 and cy + 1 < a.shape[0] and white[cy + 1, cx]:
                a[cy + 1, cx, :3] = (24, 14, 30)
    return Image.fromarray(a, "RGBA")


def frames(mask):
    lab, _ = ndimage.label(ndimage.binary_dilation(mask, iterations=3))
    boxes = [(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in ndimage.find_objects(lab)
             if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 6000]
    rows = {}
    for b in boxes:
        rows.setdefault(min(5, int((b[1] + b[3]) / 2 // 170)), []).append(b)
    return [sorted(rows[k]) for k in sorted(rows)]


if __name__ == "__main__":
    import make_grass as mg
    sheet, mask = cut_sheet()
    rows = frames(mask)
    print("vues par rangée", [len(r) for r in rows])
    conv = {}
    for ri, name in enumerate(ROWS):
        boxes = {i: b for i, b in enumerate(rows[ri])}
        ims = mg.convert(sheet, boxes, SCALE, 12, [(255, 160, 20), (250, 250, 250)], outline=False)
        conv[name] = [pupils(ims[i]) for i in range(len(rows[ri]))]
    allims = [im for n in ROWS for im in conv[n]]
    cw = max(im.width for im in allims) + 2
    ch = max(im.height for im in allims) + 1
    ncol = max(len(conv[n]) for n in ROWS)
    out = Image.new("RGBA", (cw * ncol, ch * len(ROWS)), (0, 0, 0, 0))
    for ri, name in enumerate(ROWS):
        for fi, im in enumerate(conv[name]):
            out.paste(im, (fi * cw + (cw - im.width) // 2, ri * ch + ch - im.height), im)
    out.save("assets/gfx/spider_souterrain.png")
    with open("data/creatures/spider_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/spider_layout.lua — généré par _sources/creatures/make_spider.py : ne pas modifier.\n")
        f.write("return {\n  cell_w = %d, cell_h = %d,\n  rows = {\n" % (cw, ch))
        for ri, name in enumerate(ROWS):
            f.write("    %s = { row = %d, frames = %d },\n" % (name, ri, len(conv[name])))
        f.write("  },\n}\n")
    print(out.size, cw, ch)
