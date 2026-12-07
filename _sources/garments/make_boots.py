# _sources/garments/make_boots.py — Bottes de randonnée (planche du développeur, 07/12/2026).
# Usage (depuis la racine du projet) : python3 _sources/garments/make_boots.py
# Sorties :
#   - assets/gfx/garment_boots.png : l'objet (vue de face, 1re de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__boots.png : un calque par planche du chat, même principe que le short
#     (make_short.py) : les pattes, sur les 4 dernières rangées, sont « teintes » en cuir brun (revers
#     sombre en haut), élargies d'un pixel de chaque côté et entourées d'un contour sombre ; une
#     rangée de pelage reste visible entre le short et les bottes.
import sys
sys.path.insert(0, "_sources/garments")
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
from PIL import Image
from make_short import SHEETS, W, H, is_fur, lum

LEATHER = [(110, 58, 24), (146, 82, 34), (176, 106, 46), (204, 134, 62)]   # sombre → clair
CUFF, SOLE = (52, 34, 28), (30, 20, 16)


def layer(name):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    op = out.load()
    for f in range(src.width // W):
        x0 = f * W
        bottom = max(y for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0)
        top = bottom - 3
        fill = {}
        for y in range(top, bottom + 1):
            for x in range(W):
                c = sp[x0 + x, y]
                if not is_fur(c):
                    continue
                l = lum(c)
                fill[(x, y)] = CUFF if y == top else (
                    LEATHER[3] if l > 200 else LEATHER[2] if l > 165 else LEATHER[1] if l > 130 else LEATHER[0])
        # bottes plus massives que les pattes : un pixel de cuir de chaque côté (jamais sur le pelage du
        # dessus), puis un contour sombre
        for (x, y), col in list(fill.items()):
            for nx in (x - 1, x + 1):
                if 0 <= nx < W and (nx, y) not in fill and not is_fur(sp[x0 + nx, y]):
                    fill[(nx, y)] = CUFF if y == top else LEATHER[2]
        for (x, y), col in fill.items():
            op[x0 + x, y] = col + (255,)
        for (x, y) in list(fill):
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y + 1)):
                if 0 <= nx < W and ny < H and (nx, ny) not in fill and sp[x0 + nx, ny][3] == 0:
                    op[x0 + nx, ny] = SOLE + (255,)
    out.save("assets/gfx/cat_" + name + "__boots.png")


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open("_sources/garments/boots_sheet.png").convert("RGBA")
    icon = mg.convert(sheet, {"boots": (72, 17, 262, 184)}, 0.1, 10, [(236, 160, 50)])["boots"]
    icon.save("assets/gfx/garment_boots.png")
    print("objet", icon.size)
    for n in SHEETS:
        layer(n)
    print("calques", len(SHEETS))
