# _sources/garments/make_hat.py — Chapeau d'aventurier (fedora, planche du développeur, 17/12/2026).
# Usage (depuis la racine du projet) : python3 _sources/garments/make_hat.py
# Sorties :
#   - assets/gfx/garment_hat.png : l'objet (vue de face, 1re de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__hat.png : un calque par planche du chat, posé sur la tête de chaque image.
#     Le chapeau dépasse au-dessus des images du chat : les calques ont PAD lignes de plus en haut
#     (src/render/character_sprite.lua le détecte à la hauteur de l'image et décale le dessin).
#     De face et de dos : le chapeau vu de face ; de profil : le chapeau de profil (2e ligne de la
#     planche), retourné pour les planches tournées vers la gauche.
# Réduction : moyenne des pixels opaques de la planche (fond transparent), couleurs ramenées à une
# petite palette de cuir brun, contour sombre d'un pixel.
import sys
sys.path.insert(0, "_sources/garments")
from PIL import Image
import numpy as np
from make_short import SHEETS, W, H

PAD = 6                                     # lignes ajoutées au-dessus de chaque image du chat
OUTLINE = (22, 18, 12)
PAL = [(54, 34, 30), (110, 56, 26), (150, 80, 36), (188, 110, 56), (222, 150, 90)]  # ruban, cuir sombre → clair
FRONT = (18, 22, 162, 118)                  # 1re ligne, 1re colonne : de face
SIDE = (18, 145, 162, 235)                  # 2e ligne, 1re colonne : de profil (bord vers la droite)


def convert(sheet, box, w):
    raw = np.asarray(sheet.crop(box)).astype(float)
    a = raw[:, :, :3]
    m = ((raw[:, :, 3] > 128) & (a.min(axis=2) < 235)).astype(float)
    ys, xs = np.nonzero(m)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h = max(1, round(m.shape[0] * w / m.shape[1]))

    def rs(x):
        return np.asarray(Image.fromarray(x.astype(np.float32), "F").resize((w, h), Image.BOX))
    mm = rs(m)
    col = [rs(a[:, :, c] * m) for c in range(3)]
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            if mm[y, x] >= 0.5:
                c = tuple(col[k][y, x] / mm[y, x] for k in range(3))
                q = min(PAL, key=lambda p: sum((u - v) ** 2 for u, v in zip(c, p)))
                op[x + 1, y + 1] = q + (255,)
    ow, oh = out.size
    solid = [[op[x, y][3] > 0 for x in range(ow)] for y in range(oh)]
    for y in range(oh):
        for x in range(ow):
            if not solid[y][x] and any(0 <= x + dx < ow and 0 <= y + dy < oh and solid[y + dy][x + dx]
                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                op[x, y] = OUTLINE + (255,)
    return out


def layer(name, front, side):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", (src.width, src.height + PAD), (0, 0, 0, 0))
    profile = not (name.endswith("down") or name.endswith("up"))
    hat = front
    if profile:
        hat = side if name.endswith("right") else side.transpose(Image.FLIP_LEFT_RIGHT)
    for f in range(src.width // W):
        x0 = f * W
        pts = [(x, y) for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0]
        top = min(y for _, y in pts)
        # tête : la bande opaque, 4 lignes sous le haut des oreilles, la plus proche du haut des oreilles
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
        if profile:  # de profil : un peu vers l'avant du museau (le bord avant du chapeau)
            cx += -1 if name.endswith("left") else 1
        hx = round(x0 + cx - hat.width / 2 + 0.5)
        hy = PAD + top + 7 - hat.height       # le bas du bord juste au-dessus des yeux
        out.alpha_composite(hat, (max(0, hx), max(0, hy)))
    out.save("assets/gfx/cat_" + name + "__hat.png")


if __name__ == "__main__":
    sheet = Image.open("_sources/garments/hat_sheet.png").convert("RGBA")
    icon = convert(sheet, FRONT, 17)
    icon.save("assets/gfx/garment_hat.png")
    print("objet", icon.size)
    front, side = convert(sheet, FRONT, 14), convert(sheet, SIDE, 14)
    for n in SHEETS:
        layer(n, front, side)
    print("calques", len(SHEETS), "marge", PAD)
