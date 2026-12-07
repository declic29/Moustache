# _sources/ui/make_antidote_icon.py — Icône de l'antidote pour le compteur du HUD (07/12/2026),
# dessinée pixel par pixel (en attendant une illustration du développeur) : fiole ronde en verre,
# potion verte avec reflets, col et bouchon de liège.
# Usage (depuis la racine du projet) : python3 _sources/ui/make_antidote_icon.py
# Sortie : assets/gfx/antidote_icon.png (22 × 30)
from PIL import Image

W, H = 22, 30
COLORS = {"O": (40, 22, 12), "c": (176, 120, 66), "C": (214, 160, 96), "g": (196, 226, 236),
          "L": (60, 160, 60), "l": (110, 210, 90), "d": (34, 110, 44), "h": (236, 255, 220)}


def build():
    g = [["." for _ in range(W)] for _ in range(H)]

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            g[y][x] = c
    # bouchon (rangées 1-4) et col (5-9)
    for y in range(1, 5):
        for x in range(8, 14):
            put(x, y, "C" if y == 1 or x == 8 else "c")
        put(7, y, "O"); put(14, y, "O")
    for x in range(7, 15):
        put(x, 0, "O")
    for y in range(5, 10):
        put(8, y, "O"); put(13, y, "O")
        for x in range(9, 13):
            put(x, y, "g")
    # panse ronde : cercle de rayon 8 centré en (10.5, 19)
    cx, cy, r = 10.5, 19.0, 8.6
    for y in range(9, 29):
        for x in range(W):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= r:
                if d > r - 1.2:
                    put(x, y, "O")
                elif y < 15:
                    put(x, y, "g")
                else:
                    put(x, y, "d" if (x - cx) > 3 or y > 25 else ("l" if y < 18 else "L"))
    # le col débouche dans la panse (pas de contour en travers)
    for y in range(9, 13):
        for x in range(9, 13):
            if g[y][x] in ("O", "."):
                put(x, y, "g")
        for x in (8, 13):
            if g[y][x] == ".":
                put(x, y, "O")
    # reflets
    for (x, y) in ((6, 15), (5, 17), (5, 18), (6, 20), (7, 13), (8, 12)):
        put(x, y, "h")
    return g


if __name__ == "__main__":
    g = build()
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(H):
        for x in range(W):
            if g[y][x] in COLORS:
                im.putpixel((x, y), COLORS[g[y][x]] + (255,))
    im.save("assets/gfx/antidote_icon.png")
    print(im.size)
