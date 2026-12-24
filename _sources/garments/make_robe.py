# _sources/garments/make_robe.py — Robe égyptienne dorée et bleue (planche du développeur, 21/12/2026),
# 1er équipement de l'Égypte : protège des flammes.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_robe.py
# Sorties :
#   - assets/gfx/garment_robe.png : l'objet (1re vue de face de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__robe.png : un calque par planche du chat, même principe que le plastron
#     (make_breastplate.py) : tout le torse est recouvert de lin blanc, avec le grand col bleu et or
#     (ousekh) en haut et la ceinture dorée ; sous la ceinture, une jupe de lin qui suit les jambes
#     jusqu'au-dessus des pieds, pan bleu au milieu (de face) et ourlet bleu bordé d'or.
import sys
sys.path.insert(0, "_sources/garments")
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from scipy import ndimage
from make_short import SHEETS, W, H, is_fur, lum
from make_vest import runs

LINEN = [(170, 154, 122), (204, 190, 156), (230, 220, 192), (248, 242, 222)]   # sombre → clair
BLUE, BLUE_D = (40, 76, 156), (26, 46, 104)
GOLD, GOLD_D = (234, 184, 58), (172, 120, 34)
OUTLINE = (44, 32, 20)


def linen(c):
    l = lum(c)
    return LINEN[3] if l > 205 else LINEN[2] if l > 170 else LINEN[1] if l > 135 else LINEN[0]


def layer(name):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    op = out.load()
    front, back = name.endswith("down"), name.endswith("up")
    for f in range(src.width // W):
        x0 = f * W
        bottom = max(y for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0)
        belt = bottom - (8 if back else 9)
        hem = bottom - 3
        rb = runs(sp, x0, belt)
        fill = {}
        top = bottom - 18
        if rb:
            torso = max(rb, key=len)
            cx = (torso[0] + torso[-1]) / 2
        else:  # de dos, le sac cache la ceinture : la jupe seule
            furs = [x for y in range(belt, hem + 1) for x in range(W) if is_fur(sp[x0 + x, y])]
            if not furs:
                continue
            cx = (min(furs) + max(furs)) / 2
        # haut : torse (comme le plastron), col ousekh et ceinture
        for y in (range(top, belt + 1) if rb else ()):
            rr = runs(sp, x0, y)
            if not rr:
                continue
            if back or front:
                chosen = [x for r in rr if min(abs(x - cx) for x in r) <= 5 for x in r]
            else:
                run = min(rr, key=lambda r: min(abs(x - cx) for x in r))
                if len(run) < 3:
                    continue
                chosen = run
            if not chosen:
                continue
            mid = round((min(chosen) + max(chosen)) / 2)
            for x in chosen:
                if y == belt:
                    col = GOLD if not (front and x == mid) else (255, 236, 150)   # boucle dorée
                elif y == top or y == top + 2:
                    col = GOLD
                elif y == top + 1:
                    col = BLUE if x % 2 == 0 else GOLD_D                          # col rayé bleu et or
                else:
                    col = linen(sp[x0 + x, y])
                fill[(x, y)] = col
        # bas : jupe sur le pelage des jambes, jusqu'au-dessus des pieds
        fur_belt = [x for x in range(W) if is_fur(sp[x0 + x, belt])]
        mid = round((min(fur_belt) + max(fur_belt)) / 2) if fur_belt else round(cx)
        for y in range(belt + 1, hem + 1):
            furs = [x for x in range(W) if is_fur(sp[x0 + x, y])]
            # de face et de dos : jupe d'un seul tenant, l'espace entre les jambes compris
            span = set(range(min(furs), max(furs) + 1)) if (front or back) and furs else set(furs)
            if front and furs:
                mid = round((min(furs) + max(furs)) / 2)   # pan bleu au milieu de la jupe
            for x in range(W):
                c = sp[x0 + x, y]
                if x not in span:
                    continue
                if not is_fur(c):
                    if c[3] > 0:
                        continue          # contour du chat entre les jambes : gardé
                    c = (226, 216, 186, 255)
                if y == hem:
                    col = BLUE
                elif y == hem - 1:
                    col = GOLD
                elif front and abs(x - mid) <= 1:
                    col = GOLD if (x == mid and y == belt + 2) else BLUE if x == mid else BLUE_D  # pan bleu, ankh
                else:
                    col = linen(c)
                fill[(x, y)] = col
        for (x, y), col in fill.items():
            op[x0 + x, y] = col + (255,)
        for (x, y) in list(fill):
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in fill and sp[x0 + nx, ny][3] == 0:
                    op[x0 + nx, ny] = OUTLINE + (255,)
    out.save("assets/gfx/cat_" + name + "__robe.png")


def icon():
    """1re vue de face de la planche (fond transparent), à la taille des autres objets des coffres."""
    import make_grass as mg
    sheet = Image.open("_sources/garments/robe_sheet.png").convert("RGBA")
    a = np.array(sheet)
    lab, _ = ndimage.label(ndimage.binary_dilation(a[..., 3] > 40, iterations=3))
    boxes = sorted([(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in ndimage.find_objects(lab)
                    if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 8000], key=lambda b: (b[1] // 200, b[0]))
    im = mg.convert(sheet, {"robe": boxes[0]}, 0.088, 12, [GOLD, BLUE, LINEN[3]])["robe"]
    im.save("assets/gfx/garment_robe.png")
    print("objet", boxes[0], im.size)


if __name__ == "__main__":
    icon()
    for n in SHEETS:
        layer(n)
