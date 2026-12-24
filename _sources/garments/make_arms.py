# _sources/garments/make_arms.py — Bras d'armure médiévale (planche du développeur, 17/12/2026),
# 2e équipement du Souterrain.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_arms.py
# Sorties :
#   - assets/gfx/garment_arms.png : l'objet (1re vue de face de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__arms.png : un calque par planche du chat. Les bras du chat sont trop petits
#     pour être repérés au contour : l'acier est posé d'après la silhouette du corps, des épaules aux
#     pattes avant (de face et de dos : sur les deux côtés ; de profil : sur le bord avant), élargi d'un
#     pixel vers l'extérieur ; épaulière plus claire en haut, gantelet en bas, contour sombre. Seul le
#     pelage proche du torse compte (pas la queue ni le sac).
import sys
sys.path.insert(0, "_sources/garments")
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
from PIL import Image
from make_short import SHEETS, W, H, is_fur, lum
from make_vest import runs

STEEL = [(70, 74, 92), (104, 110, 130), (140, 146, 166), (186, 192, 210)]   # sombre → clair
OUTLINE = (28, 28, 38)


def layer(name):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    op = out.load()
    back = name.endswith("up")
    side = name.endswith("left") and "left" or name.endswith("right") and "right" or None
    for f in range(src.width // W):
        x0 = f * W
        bottom = max(y for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0)
        belt = bottom - (8 if back else 9)
        rb = runs(sp, x0, belt)
        if not rb:
            continue
        torso = max(rb, key=len)
        cx = (torso[0] + torso[-1]) / 2
        top = bottom - 15
        fill = {}
        for y in range(top, bottom - 6):
            # pelage du corps sur cette rangée : bandes à 4 px au plus du milieu du torse (pas la queue)
            xs = [x for r in runs(sp, x0, y) if min(abs(x - cx) for x in r) <= 6 for x in r]
            if not xs:
                continue
            lo, hi = min(xs), max(xs)
            if side == "left":
                cols = [lo - 1, lo, lo + 1, lo + 2]
            elif side == "right":
                cols = [hi - 2, hi - 1, hi, hi + 1]
            else:
                cols = [lo - 1, lo, lo + 1, hi - 1, hi, hi + 1]
            for x in cols:
                c = sp[x0 + x, y] if 0 <= x < W else (0, 0, 0, 0)
                if c[3] > 0 and not is_fur(c) and lum(c) > 60:
                    continue  # le sac, les bretelles : jamais recouverts
                if 0 <= x < W:
                    l = lum(sp[x0 + x, y]) if sp[x0 + x, y][3] > 0 else 150
                    if y <= top + 2:
                        col = STEEL[3]          # épaulière
                    elif y >= bottom - 8:
                        col = STEEL[1]          # gantelet
                    else:
                        col = STEEL[2] if l > 190 else STEEL[1] if l > 140 else STEEL[0]
                    fill[(x, y)] = col
        for (x, y), col in fill.items():
            op[x0 + x, y] = col + (255,)
        for (x, y) in list(fill):
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in fill and sp[x0 + nx, ny][3] == 0:
                    op[x0 + nx, ny] = OUTLINE + (255,)
    out.save("assets/gfx/cat_" + name + "__arms.png")


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open("_sources/garments/arms_sheet.png").convert("RGBA")
    icon = mg.convert(sheet, {"arms": (100, 108, 150, 270)}, 0.14, 10, [(236, 240, 255)])["arms"]
    icon.save("assets/gfx/garment_arms.png")
    print("objet", icon.size)
    for n in SHEETS:
        layer(n)
