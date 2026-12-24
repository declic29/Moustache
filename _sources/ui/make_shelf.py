# _sources/ui/make_shelf.py — Étagère de présentation des artefacts (écran de score, 17/12/2026).
# Usage (depuis la racine du projet) : python3 _sources/ui/make_shelf.py
# Sortie : assets/gfx/artifact_shelf.png, planche de bois vue de 3/4 (dessus clair, chant avec veines)
# sur deux consoles. 5 places de 48 px (les 5 temples d'un monde) ; le dessus de la planche est à
# TOP_Y (les artefacts y posent leur base). Dessinée à la main en Python, palette bois du jeu.
import random
from PIL import Image

SLOTS, SLOT_W, MARGIN = 5, 48, 8
W = SLOTS * SLOT_W + 2 * MARGIN       # 256
TOP_Y = 3                             # ligne où posent les artefacts (milieu du dessus)
OUT = (34, 20, 10)
TOP = [(150, 98, 52), (176, 120, 66), (198, 142, 84)]       # dessus : sombre → clair
FRONT = [(92, 54, 26), (112, 68, 34), (132, 82, 42)]        # chant
BRACKET = [(84, 50, 24), (108, 66, 32)]


def main():
    rnd = random.Random(7)
    top_h, front_h, br_h = 6, 7, 11
    H = 1 + top_h + front_h + br_h + 1
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = im.load()
    # dessus de la planche (bords arrondis d'un pixel)
    for y in range(1, 1 + top_h):
        for x in range(1, W - 1):
            t = TOP[2] if y == 1 else TOP[1] if y < top_h - 1 else TOP[0]
            p[x, y] = t + (255,)
    # chant avec veines horizontales
    veins = {1 + top_h + rnd.randrange(1, front_h - 1): [] for _ in range(3)}
    for y in range(1 + top_h, 1 + top_h + front_h):
        for x in range(1, W - 1):
            c = FRONT[2] if y == 1 + top_h else FRONT[1]
            if y in veins and rnd.random() < 0.55:
                c = FRONT[0]
            if y == top_h + front_h:
                c = FRONT[0]
            p[x, y] = c + (255,)
    # consoles (équerres) sous la planche
    y0 = 1 + top_h + front_h
    for bx in (MARGIN + 18, W - MARGIN - 18 - 8):
        for dy in range(br_h):
            w = max(2, 8 - dy * 7 // br_h)
            for dx in range(w):
                p[bx + dx, y0 + dy] = (BRACKET[1] if dx < w - 1 else BRACKET[0]) + (255,)
    # contour sombre
    solid = [[p[x, y][3] > 0 for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if not solid[y][x] and any(0 <= x + dx < W and 0 <= y + dy < H and solid[y + dy][x + dx]
                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                p[x, y] = OUT + (255,)
    im.save("assets/gfx/artifact_shelf.png")
    print("étagère", im.size, "places", SLOTS, "dessus à", TOP_Y)


if __name__ == "__main__":
    main()
