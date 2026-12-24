# _sources/garments/make_breastplate.py — Plastron d'armure médiévale (planche du développeur,
# 18/12/2026), 3e équipement du Souterrain.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_breastplate.py
# Sorties :
#   - assets/gfx/garment_breastplate.png : l'objet (1re vue de face de la planche) qui sort du coffre ;
#     la planche a un fond sombre opaque : il est retiré à la couleur (écart au fond > 40).
#   - assets/gfx/cat_<anim>__breastplate.png : un calque par planche du chat, même principe que la veste
#     (make_vest.py) mais fermé : tout le torse, de sous la tête jusqu'à la ceinture, est recouvert
#     d'acier (reflet central, ceinture de cuir en bas, contour sombre). De dos : tout ce qui dépasse
#     du sac.
import sys
sys.path.insert(0, "_sources/garments")
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
import numpy as np
from PIL import Image
from make_short import SHEETS, W, H, is_fur, lum
from make_vest import runs

STEEL = [(70, 74, 92), (104, 110, 130), (140, 146, 166), (186, 192, 210)]   # sombre → clair
BELT, TRIM, OUTLINE = (96, 60, 36), (196, 150, 70), (28, 28, 38)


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
        rb = runs(sp, x0, belt)
        if not rb:
            continue
        torso = max(rb, key=len)
        cx = (torso[0] + torso[-1]) / 2
        top = bottom - 18
        fill = {}
        for y in range(top, belt + 1):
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
            mid = (min(chosen) + max(chosen)) / 2
            for x in chosen:
                l = lum(sp[x0 + x, y])
                if y == belt:
                    col = BELT
                elif y == top:
                    col = TRIM                        # liseré doré du col
                elif abs(x - mid) < 1:
                    col = STEEL[3]                    # arête centrale
                else:
                    col = STEEL[2] if l > 190 else STEEL[1] if l > 140 else STEEL[0]
                fill[(x, y)] = col
        for (x, y), col in fill.items():
            op[x0 + x, y] = col + (255,)
        for (x, y) in list(fill):
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in fill and sp[x0 + nx, ny][3] == 0:
                    op[x0 + nx, ny] = OUTLINE + (255,)
    out.save("assets/gfx/cat_" + name + "__breastplate.png")


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open("_sources/garments/breastplate_sheet.png").convert("RGBA")
    a = np.array(sheet)
    bg = a[5, 5, :3].astype(int)
    a[..., 3] = np.where(np.abs(a[..., :3].astype(int) - bg).sum(axis=2) > 40, 255, 0)
    sheet = Image.fromarray(a, "RGBA")
    icon = mg.convert(sheet, {"breastplate": (110, 102, 194, 213)}, 0.2, 10, [(236, 240, 255), (220, 170, 80)])["breastplate"]
    icon.save("assets/gfx/garment_breastplate.png")
    print("objet", icon.size)
    for n in SHEETS:
        layer(n)
