# _sources/garments/make_greaves.py — Jambières d'armure médiévale (planche du développeur, 17/12/2026),
# 1er équipement du Souterrain.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_greaves.py
# Sorties :
#   - assets/gfx/garment_greaves.png : l'objet (vue de face, 1re de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__greaves.png : un calque par planche du chat, même principe que les bottes
#     (make_boots.py), en plus haut : les 8 dernières rangées des pattes sont recouvertes d'acier
#     (sangle de cuir en haut, genouillère plus claire au milieu, reflets), élargies d'un pixel de chaque
#     côté et entourées d'un contour sombre.
import sys
sys.path.insert(0, "_sources/garments")
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
from PIL import Image
from make_short import SHEETS, W, H, is_fur, lum

STEEL = [(70, 74, 92), (104, 110, 130), (140, 146, 166), (186, 192, 210)]   # sombre → clair
STRAP, OUTLINE = (98, 62, 40), (28, 28, 38)
ROWS = 8


def layer(name):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    op = out.load()
    for f in range(src.width // W):
        x0 = f * W
        bottom = max(y for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0)
        top = bottom - (ROWS - 1)
        knee = top + 3
        fill = {}
        for y in range(top, bottom + 1):
            for x in range(W):
                c = sp[x0 + x, y]
                if not is_fur(c):
                    continue
                l = lum(c)
                if y == top:
                    col = STRAP
                elif y == knee:
                    col = STEEL[3] if l > 150 else STEEL[2]
                elif y == bottom:
                    col = STEEL[0]
                else:
                    col = STEEL[2] if l > 200 else STEEL[1] if l > 140 else STEEL[0]
                fill[(x, y)] = col
        # un pixel d'acier de chaque côté (jamais sur le pelage du dessus), puis le contour sombre
        for (x, y), col in list(fill.items()):
            for nx in (x - 1, x + 1):
                if 0 <= nx < W and (nx, y) not in fill and not is_fur(sp[x0 + nx, y]) and y > top:
                    fill[(nx, y)] = STEEL[1]
        for (x, y), col in fill.items():
            op[x0 + x, y] = col + (255,)
        for (x, y) in list(fill):
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y + 1)):
                if 0 <= nx < W and ny < H and (nx, ny) not in fill and sp[x0 + nx, ny][3] == 0:
                    op[x0 + nx, ny] = OUTLINE + (255,)
    out.save("assets/gfx/cat_" + name + "__greaves.png")


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open("_sources/garments/greaves_sheet.png").convert("RGBA")
    icon = mg.convert(sheet, {"greaves": (84, 87, 135, 269)}, 0.13, 10, [(236, 240, 255)])["greaves"]
    icon.save("assets/gfx/garment_greaves.png")
    print("objet", icon.size)
    for n in SHEETS:
        layer(n)
