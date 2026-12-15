# _sources/ui/make_parchment.py — Parchemin des noms de temples sur la carte du monde (15/12/2026),
# dessiné pixel par pixel : rouleau à chaque bout, papier au milieu (étiré à la longueur du nom).
# Usage (depuis la racine du projet) : python3 _sources/ui/make_parchment.py
# Sortie : assets/gfx/parchment.png (48 × 20) : rouleau gauche 0-8, papier 9-38, rouleau droit 39-47.
from PIL import Image

W, H = 48, 20
OUT = (58, 34, 16)
PAPER = [(246, 228, 184), (236, 212, 160), (222, 190, 132), (196, 156, 98)]   # clair → foncé
ROLL = [(250, 232, 190), (230, 202, 146), (200, 162, 104), (160, 118, 68), (120, 82, 44)]


def build():
    px = {}
    # papier : rangées 3 à 16, contour en haut et en bas, bords légèrement brunis
    for x in range(7, 41):
        px[(x, 3)] = OUT
        px[(x, 16)] = OUT
        for y in range(4, 16):
            if y in (4, 15):
                c = PAPER[2]
            elif y in (5, 14):
                c = PAPER[1]
            else:
                c = PAPER[0]
            px[(x, y)] = c
    # quelques taches de vieux papier
    for (x, y) in ((13, 6), (14, 6), (27, 12), (33, 7), (20, 13), (36, 11)):
        px[(x, y)] = PAPER[1]
    # rouleaux : cylindres verticaux de 9 px de large, sur toute la hauteur
    for x0 in (0, 39):
        for y in range(0, H):
            for dx in range(9):
                x = x0 + dx
                if y in (0, H - 1) or dx in (0, 8):
                    if not ((y in (0, H - 1)) and dx in (0, 8)):
                        px[(x, y)] = OUT
                    continue
                shade = [3, 2, 1, 0, 0, 1, 2, 3][dx - 1] if dx <= 8 else 3
                if y in (1, H - 2):
                    shade = min(4, shade + 1)          # extrémités du rouleau plus sombres
                px[(x, y)] = ROLL[shade]
        # spirale du rouleau (bout visible) : un trait sombre en haut et en bas
        for dx in (3, 4, 5):
            px[(x0 + dx, 1)] = ROLL[4]
            px[(x0 + dx, H - 2)] = ROLL[4]
    return px


if __name__ == "__main__":
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for (x, y), c in build().items():
        im.putpixel((x, y), c + (255,))
    im.save("assets/gfx/parchment.png")
    print(im.size)
