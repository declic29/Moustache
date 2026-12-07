# _sources/garments/make_vest.py — Veste d'aventurier ouverte sans manches (planche du développeur,
# 07/12/2026). Usage (depuis la racine du projet) : python3 _sources/garments/make_vest.py
# Sorties :
#   - assets/gfx/garment_vest.png : l'objet (vue de face, 1re de la planche) qui sort du coffre ;
#   - assets/gfx/cat_<anim>__vest.png : un calque par planche du chat, même principe que le short
#     (make_short.py) : le torse, de sous la tête jusqu'à la ceinture, est « teint » en cuir. Seule la
#     bande de pelage du torse est teinte (les bras, séparés par le contour, restent nus : sans
#     manches) ; de face, le torse entre les bretelles du sac reste en pelage (veste ouverte),
#     bordé de sombre, et les pans couvrent les côtés. Les fonds gris semi-transparents de la planche sont ignorés.
import sys
sys.path.insert(0, "_sources/garments")
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
from PIL import Image
from make_short import SHEETS, W, H, is_fur, lum

LEATHER = [(104, 52, 24), (140, 74, 34), (172, 98, 46), (200, 126, 64)]   # sombre → clair
EDGE = (78, 38, 18)                                                      # bord sombre des pans ouverts


def runs(sp, x0, y):
    out, cur = [], []
    for x in range(W):
        if is_fur(sp[x0 + x, y]):
            cur.append(x)
        elif cur:
            out.append(cur); cur = []
    if cur:
        out.append(cur)
    return out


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
        # centre du torse : milieu du pelage à la ceinture
        rb = runs(sp, x0, belt)
        if not rb:
            continue
        torso = max(rb, key=len)
        cx = (torso[0] + torso[-1]) / 2
        for y in range(bottom - 18, belt):
            rr = runs(sp, x0, y)
            if not rr:
                continue
            mid = round(cx)
            if back or front:
                chosen = [x for r in rr for x in r]           # de dos : tout ce qui dépasse du sac
            else:
                run = min(rr, key=lambda r: min(abs(x - cx) for x in r))
                if len(run) < 3:
                    continue
                chosen = run
            centre = min(rr, key=lambda r: min(abs(x - cx) for x in r)) if front else []
            for x in chosen:
                c = sp[x0 + x, y]
                if front and x in centre:
                    # de face : le torse visible entre les bretelles reste en pelage (veste ouverte),
                    # bordé d'un pixel sombre de chaque côté ; les pans sont de part et d'autre
                    if x in (centre[0], centre[-1]) and len(centre) >= 4:
                        op[x0 + x, y] = EDGE + (255,)
                    continue
                l = lum(c)
                col = LEATHER[3] if l > 200 else LEATHER[2] if l > 165 else LEATHER[1] if l > 130 else LEATHER[0]
                op[x0 + x, y] = col + (255,)
    out.save("assets/gfx/cat_" + name + "__vest.png")


if __name__ == "__main__":
    import make_grass as mg
    sheet = Image.open("_sources/garments/vest_sheet.png").convert("RGBA")
    icon = mg.convert(sheet, {"vest": (59, 8, 250, 218)}, 0.095, 10, [(236, 190, 70)])["vest"]
    icon.save("assets/gfx/garment_vest.png")
    print("objet", icon.size)
    for n in SHEETS:
        layer(n)
    print("calques", len(SHEETS))
