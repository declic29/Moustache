# _sources/decor/make_bone_decor.py — Convertit les illustrations d'ossements en pixel art 16 bits.
# Usage (depuis la racine du projet) : python3 _sources/decor/make_bone_decor.py
# Sortie : assets/gfx/decor_bones.png (planche horizontale : tas d'os, tas de crânes), contour sombre,
# palette réduite. Les tailles sont pensées pour des cases de 16 px (le chat fait 34 px de haut).
from PIL import Image

SRC = "_sources/decor/"
ITEMS = [  # fichier, largeur cible en pixels
    ("089-pile-of-bones.png", 26),
    ("090-small-pile-of-skulls.png", 22),
]
OUTLINE = (74, 40, 18, 255)


# Palette fixe du décor (tons os, roche, feuillage) : chaque bloc prend la couleur la plus proche
PALETTE = [
    (246, 226, 190), (228, 196, 150), (196, 152, 108),   # os : clair, moyen, ombre
    (176, 122, 104), (132, 88, 76),                      # roche : clair, sombre
    (176, 186, 60), (112, 132, 40),                      # feuilles : clair, sombre
]
DARK = (92, 52, 30)       # traits intérieurs (contours, orbites)


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def nearest(c):
    return min(PALETTE, key=lambda p: sum((a - b) ** 2 for a, b in zip(c, p)))


def pixelize(path, target_w):
    """Réduction par blocs qui garde les traits sombres (orbites, contours intérieurs)."""
    im = Image.open(SRC + path).convert("RGBA")
    im = im.crop(im.getbbox())
    w, h = im.size
    tw = target_w - 2
    bs = w / tw
    th = max(1, round(h / bs))
    src = im.load()
    small = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    sp = small.load()
    for by in range(th):
        for bx in range(tw):
            x0, x1 = int(bx * bs), max(int(bx * bs) + 1, int((bx + 1) * bs))
            y0, y1 = int(by * bs), max(int(by * bs) + 1, int((by + 1) * bs))
            n = opaque = dark = 0
            acc = [0, 0, 0]
            for y in range(y0, min(y1, h)):
                for x in range(x0, min(x1, w)):
                    r, g, b, a = src[x, y]
                    n += 1
                    if a < 128:
                        continue
                    opaque += 1
                    if lum((r, g, b)) < 105:
                        dark += 1
                    else:
                        acc[0] += r; acc[1] += g; acc[2] += b
            if n == 0 or opaque / n < 0.45:
                continue
            light = opaque - dark
            if dark / opaque > 0.30 or light == 0:
                sp[bx, by] = DARK + (255,)
            else:
                sp[bx, by] = nearest((acc[0] / light, acc[1] / light, acc[2] / light)) + (255,)
    out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
    out.paste(small, (1, 1))
    op = out.load()
    W, H = out.size
    solid = [[op[x, y][3] > 0 for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if not solid[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and solid[ny][nx]:
                        op[x, y] = OUTLINE
                        break
    return out


if __name__ == "__main__":
    sprites = [pixelize(f, w) for f, w in ITEMS]
    cell_w = max(s.width for s in sprites)
    cell_h = max(s.height for s in sprites)
    sheet = Image.new("RGBA", (cell_w * len(sprites), cell_h), (0, 0, 0, 0))
    for i, s in enumerate(sprites):
        # posé en bas, centré dans sa cellule
        sheet.paste(s, (i * cell_w + (cell_w - s.width) // 2, cell_h - s.height))
        print(ITEMS[i][0], s.size)
    sheet.save("assets/gfx/decor_bones.png")
    print("cellule", cell_w, cell_h)
