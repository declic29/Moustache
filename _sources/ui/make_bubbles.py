# _sources/ui/make_bubbles.py — Bulles de BD animées (planche du développeur, 07/12/2026).
# Usage (depuis la racine du projet) : python3 _sources/ui/make_bubbles.py
# La planche est sur un faux damier gris (pas de transparence) : le fond est retiré par remplissage
# depuis les bords sur les gris neutres (les petits traits de mouvement gris partent avec lui).
# 12 bulles : 1-4 apparition, 5-8 bulle pleine (5-6 calmes, 7-8 avec « ! »), 9-12 disparition.
# Sortie : assets/gfx/speech_bubbles.png (une rangée, cases de même taille) + data/speech_bubbles_layout.lua
# (rectangle de chaque bulle, pointe de la queue et corps de la bulle, étiré autour du texte). Réduction ×0,25.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage

SCALE = 0.25


def remove_checker(im):
    a = np.array(im.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    sat = np.max(a, axis=2) - np.min(a, axis=2)
    lum = (r + g + b) / 3
    grey = (sat < 14) & (lum > 60) & (lum < 252)
    lab, _ = ndimage.label(grey)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    rgba = np.dstack([a, np.where(bg, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


if __name__ == "__main__":
    import make_grass as mg
    mg.keep_main = lambda im: im.crop(im.getbbox())   # garder les « ! » détachés de la bulle
    sheet = remove_checker(Image.open("_sources/ui/speech_bubbles_sheet.png"))
    al = np.array(sheet)[..., 3] > 0
    lab, n = ndimage.label(ndimage.binary_dilation(al, iterations=14))
    boxes = []
    for s in ndimage.find_objects(lab):
        h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
        if h > 60 and w > 60:
            boxes.append((s[1].start, s[0].start, s[1].stop, s[0].stop))
    boxes.sort(key=lambda b: (b[1] // 300, b[0]))
    assert len(boxes) == 12, boxes
    frames = mg.convert(sheet, {i: b for i, b in enumerate(boxes)}, SCALE, 6, [(255, 246, 232)], outline=False)
    cw = max(f.width for f in frames.values()) + 2
    ch = max(f.height for f in frames.values()) + 2
    out = Image.new("RGBA", (cw * 12, ch), (0, 0, 0, 0))
    layout = []
    for i in range(12):
        f = frames[i]
        x, y = i * cw + (cw - f.width) // 2, ch - f.height - 1      # posées en bas de la case
        out.paste(f, (x, y))
        fa = np.array(f)[..., 3] > 0
        ys, xs = np.nonzero(fa)
        tip_y = ys.max()
        tip_x = int(xs[ys == tip_y].mean())
        # corps de la bulle (sans la queue ni les « ! ») : la plus grande zone ; en hauteur, de la rangée la
        # plus large vers le bas jusqu'à ce qu'elle devienne plus étroite que la moitié de sa largeur (début de la queue)
        lab2, n2 = ndimage.label(fa)
        sizes = ndimage.sum(fa, lab2, range(1, n2 + 1))
        main = lab2 == (int(np.argmax(sizes)) + 1)
        rows = main.sum(axis=1)
        top = int(np.nonzero(rows)[0].min())
        bot = int(np.argmax(rows))
        while bot + 1 < len(rows) and rows[bot + 1] >= rows.max() * 0.5:
            bot += 1
        cols = np.nonzero(main[top:bot + 1].any(axis=0))[0]
        layout.append((x, y, f.width, f.height, x + tip_x, y + int(tip_y),
                       x + int(cols.min()), y + top, int(cols.max() - cols.min() + 1), bot - top + 1))
    out.save("assets/gfx/speech_bubbles.png")
    with open("data/speech_bubbles_layout.lua", "w", encoding="utf-8") as fh:
        fh.write("-- data/speech_bubbles_layout.lua — généré par _sources/ui/make_bubbles.py (ne pas modifier à la main)\n")
        fh.write("-- Pour chaque bulle : rectangle dans assets/gfx/speech_bubbles.png, pointe (tx, ty) de la queue,\n-- corps (bx, by, bw, bh) sans la queue ni les « ! ».\n")
        fh.write("return {\n")
        for (x, y, w, h, tx, ty, bx, by, bw, bh) in layout:
            fh.write(f"  {{ x = {x}, y = {y}, w = {w}, h = {h}, tx = {tx}, ty = {ty}, "
                     f"bx = {bx}, by = {by}, bw = {bw}, bh = {bh} }},\n")
        fh.write("}\n")
    print(out.size, layout)
