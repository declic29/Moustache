# _sources/garments/make_nemes.py — Némès de pharaon (coiffe rayée bleu et or à cobra, planche du
# développeur, 21/12/2026), 2e équipement de l'Égypte : 30 secondes de plus pour s'échapper.
# Même principe que le casque d'armure (make_helmet.py) : un calque par planche du chat, la coiffe posée
# sur la tête de chaque image, plus haute que les images du chat (PAD lignes ajoutées en haut,
# src/render/character_sprite.lua décale le dessin). De face : 1re vue de la rangée 1 ; de profil : 1re
# vue de la rangée 2 (cobra à droite), retournée pour la gauche ; de dos : 2e vue de la rangée 4.
# La planche n'a pas de vraie transparence : le damier gris et blanc dessiné est retiré (gris clairs
# neutres). L'intérieur sombre de la coiffe (visage) est laissé transparent : on voit la tête du chat.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_nemes.py
# Sorties : assets/gfx/garment_nemes.png (objet du coffre) et assets/gfx/cat_<anim>__nemes.png.
import sys
sys.path.insert(0, "_sources/garments")
import numpy as np
from PIL import Image
from scipy import ndimage
import make_helmet as mh
from make_short import SHEETS, W, H

PAD = 12
mh.OUTLINE = (30, 22, 14)
mh.PAL = [(24, 38, 104), (40, 72, 164), (78, 118, 206),           # bleus
          (164, 114, 28), (226, 176, 48), (252, 222, 116)]         # ors
FRONT = (28, 8, 188, 169)
SIDE = (23, 201, 181, 355)    # profil droit
BACK = (252, 543, 412, 674)


def load():
    rgb = np.array(Image.open("_sources/garments/nemes_sheet.png").convert("RGB"))
    a = rgb.astype(int)
    bg = (a.max(2) - a.min(2) < 14) & (a.min(2) > 150)
    m = ndimage.binary_opening(~bg, iterations=1)
    m = ndimage.binary_fill_holes(m)   # rayures claires à l'intérieur : gardées
    return Image.fromarray(np.dstack([rgb, (m * 255).astype(np.uint8)]), "RGBA")


def layer(name, front, back, side):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", (src.width, src.height + PAD), (0, 0, 0, 0))
    if name.endswith("down"):
        hat = front
    elif name.endswith("up"):
        hat = back
    else:
        hat = side if name.endswith("right") else side.transpose(Image.FLIP_LEFT_RIGHT)
    profile = not (name.endswith("down") or name.endswith("up"))
    for f in range(src.width // W):
        x0 = f * W
        pts = [(x, y) for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0]
        top = min(y for _, y in pts)
        ears = [x for x, y in pts if y <= top + 1]
        ex = sum(ears) / len(ears)
        row = top + 4
        runs, cur = [], []
        for x in range(W):
            if sp[x0 + x, row][3] > 0:
                cur.append(x)
            elif cur:
                runs.append(cur); cur = []
        if cur:
            runs.append(cur)
        head = min(runs, key=lambda r: min(abs(x - ex) for x in r))
        cx = (head[0] + head[-1]) / 2
        if profile:
            cx += 1 if name.endswith("left") else -1   # la coiffe tombe derrière la tête
        hx = round(x0 + cx - hat.width / 2 + 0.5)
        hy = PAD + top - 2                            # le haut de la coiffe couvre les oreilles
        out.alpha_composite(hat, (max(0, hx), max(0, hy)))
    out.save("assets/gfx/cat_" + name + "__nemes.png")


if __name__ == "__main__":
    sheet = load()
    icon = mh.convert(sheet, FRONT, 18)
    icon.save("assets/gfx/garment_nemes.png")
    print("objet", icon.size)
    front, back, side = mh.convert(sheet, FRONT, 18), mh.convert(sheet, BACK, 18), mh.convert(sheet, SIDE, 16)
    print("coiffe", front.size, back.size, side.size)
    for n in SHEETS:
        layer(n, front, back, side)
