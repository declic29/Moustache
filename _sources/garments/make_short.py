# _sources/garments/make_short.py — Short d'aventurier (planche du développeur, 07/12/2026).
# Usage (depuis la racine du projet) : python3 _sources/garments/make_short.py
# Sorties :
#   - assets/gfx/garment_short.png : l'objet (vue de face, 1re de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__short.png : un calque par planche du chat. Le chat ne fait que 34 px :
#     un dessin collé par-dessus ne suivrait pas la marche, on « teint » donc ses hanches en kaki
#     (ceinture brune et boucle dorée sur les vues de face), image par image. Le calque est dessiné
#     par-dessus le chat (src/render/character_sprite.lua).
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
from PIL import Image

KHAKI = [(98, 66, 34), (134, 94, 50), (166, 120, 66), (192, 148, 88)]   # sombre → clair
BELT, BUCKLE = (62, 34, 18), (240, 200, 70)
SHEETS = ["idle_right", "walk_right", "idle_left", "walk_left", "idle_down", "walk_down", "idle_up", "walk_up"]
W, H = 37, 34


def is_fur(c):
    r, g, b, a = c
    return a > 0 and r > 150 and b < 130 and r > g


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def layer(name):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    op = out.load()
    front = name.endswith("down")
    back = name.endswith("up")
    for f in range(src.width // W):
        x0 = f * W
        bottom = max(y for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0)
        belt = bottom - (8 if back else 9)        # de dos, le sac à dos descend plus bas
        hem = bottom - 5
        fur_belt = [x for x in range(W) if is_fur(sp[x0 + x, belt])]
        mid = (min(fur_belt) + max(fur_belt)) // 2 if fur_belt else None
        for y in range(belt, hem + 1):
            for x in range(W):
                c = sp[x0 + x, y]
                if not is_fur(c):
                    continue
                if y == belt:
                    col = BUCKLE if front and x == mid else BELT
                else:
                    l = lum(c)
                    col = KHAKI[3] if l > 200 else KHAKI[2] if l > 165 else KHAKI[1] if l > 130 else KHAKI[0]
                op[x0 + x, y] = col + (255,)
    out.save("assets/gfx/cat_" + name + "__short.png")


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open("_sources/garments/short_sheet.png").convert("RGBA")
    icon = mg.convert(sheet, {"short": (46, 47, 263, 234)}, 0.085, 10, [])["short"]
    icon.save("assets/gfx/garment_short.png")
    print("objet", icon.size)
    for n in SHEETS:
        layer(n)
    print("calques", len(SHEETS))
