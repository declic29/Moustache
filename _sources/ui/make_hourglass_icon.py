# _sources/ui/make_hourglass_icon.py — Icône du sablier pour le compteur du HUD (07/12/2026), dessinée
# pixel par pixel (en attendant une illustration du développeur) : montants de bois, verre bleuté,
# sable doré (haut à moitié plein, filet qui coule, tas en bas).
# Usage (depuis la racine du projet) : python3 _sources/ui/make_hourglass_icon.py
# Sortie : assets/gfx/hourglass_icon.png (22 × 30)
from PIL import Image

W, H = 22, 30
# demi-largeur du verre par rangée (4 à 24) : bulbe du haut, col, bulbe du bas
HALF = {4: 5, 5: 5, 6: 5, 7: 5, 8: 4, 9: 3, 10: 2, 11: 1, 12: 1, 13: 1, 14: 1, 15: 2, 16: 3, 17: 4,
        18: 5, 19: 5, 20: 5, 21: 5, 22: 5, 23: 5}


def build():
    g = [["." for _ in range(W)] for _ in range(H)]
    for y in (0, 3, 24, 27):
        for x in range(W):
            g[y][x] = "O"
    for y in (1, 25):
        g[y] = ["O"] + ["W"] * (W - 2) + ["O"]
    for y in (2, 26):
        g[y] = ["O"] + ["w"] * (W - 2) + ["O"]
    for y in range(4, 24):
        for x in (2, 4, 17, 19):
            g[y][x] = "O"
        g[y][3] = g[y][18] = "w"
        hw = HALF[y]
        x0, x1 = 11 - hw, 10 + hw          # verre centré entre les colonnes 10 et 11
        g[y][x0 - 1] = g[y][x1 + 1] = "O"
        for x in range(x0, x1 + 1):
            g[y][x] = "g"
        # sable : haut du bulbe supérieur, filet au centre, tas en bas
        if 6 <= y <= 9:
            for x in range(x0, x1 + 1):
                g[y][x] = "S" if (x in (x0, x1) or y == 6) else "s"
        if 10 <= y <= 19:
            g[y][10] = g[y][11] = "S" if y < 18 else g[y][10]
        if y >= 19:
            pile = (y - 18) * 2
            for x in range(max(x0, 11 - pile), min(x1, 10 + pile) + 1):
                g[y][x] = "S" if y == 19 or x in (11 - pile, 10 + pile) else "s"
    return ["".join(r) for r in g]


ART = build()
COLORS = {"O": (40, 22, 12), "W": (196, 128, 66), "w": (140, 84, 40), "g": (176, 214, 226),
          "S": (246, 196, 82), "s": (214, 150, 52)}

if __name__ == "__main__":
    w, h = max(len(r) for r in ART), len(ART)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(ART):
        for x, c in enumerate(row):
            if c in COLORS:
                im.putpixel((x, y), COLORS[c] + (255,))
    im.save("assets/gfx/hourglass_icon.png")
    print(im.size)
