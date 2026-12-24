# _sources/garments/make_helmet.py — Casque d'armure médiévale (planche du développeur, 18/12/2026),
# 4e équipement du Souterrain. Même principe que le chapeau (make_hat.py) : un calque par planche du
# chat, le casque posé sur la tête de chaque image, plus haut que les images du chat (PAD lignes ajoutées
# en haut, src/render/character_sprite.lua décale le dessin). De face : la 1re vue de face de la rangée
# « idle » ; de dos : la 1re vue arrière ; de profil : la 1re vue « profil droit », retournée pour la
# gauche. La planche a un fond sombre opaque : retiré à la couleur (écart au fond > 45). L'intérieur
# sombre du casque (ouverture du visage) est laissé transparent : on voit la tête du chat.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_helmet.py
# Sorties : assets/gfx/garment_helmet.png (objet du coffre) et assets/gfx/cat_<anim>__helmet.png.
import sys
sys.path.insert(0, "_sources/garments")
import numpy as np
from PIL import Image
from make_short import SHEETS, W, H

PAD = 12
OUTLINE = (24, 24, 34)
PAL = [(58, 62, 84), (92, 100, 130), (130, 140, 170), (176, 186, 214), (226, 232, 246),  # acier
       (150, 104, 36), (214, 160, 56), (66, 46, 40)]                                       # dorures, cuir
FRONT = (125, 264, 189, 342)
BACK = (608, 263, 672, 347)
SIDE = (848, 265, 913, 345)   # profil droit


def load():
    a = np.array(Image.open("_sources/garments/helmet_sheet.png").convert("RGBA"))
    bg = a[5, 5, :3].astype(int)
    a[..., 3] = np.where(np.abs(a[..., :3].astype(int) - bg).sum(axis=2) > 45, 255, 0)
    return Image.fromarray(a, "RGBA")


def convert(sheet, box, w):
    raw = np.asarray(sheet.crop(box)).astype(float)
    a = raw[:, :, :3]
    m = (raw[:, :, 3] > 128).astype(float)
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
                if max(c) < 75:
                    continue  # intérieur sombre du casque : transparent (on voit la tête du chat)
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
            cx += -1 if name.endswith("left") else 1
        hx = round(x0 + cx - hat.width / 2 + 0.5)
        hy = PAD + top + 9 - hat.height      # le bord du casque juste au-dessus des yeux
        out.alpha_composite(hat, (max(0, hx), max(0, hy)))
    out.save("assets/gfx/cat_" + name + "__helmet.png")


if __name__ == "__main__":
    sheet = load()
    icon = convert(sheet, FRONT, 17)
    icon.save("assets/gfx/garment_helmet.png")
    print("objet", icon.size)
    front, back, side = convert(sheet, FRONT, 15), convert(sheet, BACK, 15), convert(sheet, SIDE, 15)
    print("casque", front.size, back.size, side.size)
    for n in SHEETS:
        layer(n, front, back, side)
