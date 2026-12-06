# _sources/items/make_chest.py — Coffre au trésor animé (planche du développeur, 4×4 images) converti en
# pixel art 16 bits, toutes les images à la même échelle, pied du coffre aligné en bas.
# Ordre des images : 1–4 ouverture, 5–8 ouvert, 9–12 fermeture, 13–16 fermé.
# Usage (depuis la racine du projet) : python3 _sources/items/make_chest.py
# Sortie : assets/gfx/chest_treasure.png (16 images en une rangée, cases de même taille).
from PIL import Image

SRC = "_sources/items/chest_treasure_sheet.png"
ROWS = [(20, 245), (273, 502), (541, 758), (812, 999)]
COLS = [
    [(74, 335), (449, 713), (825, 1090), (1201, 1468)],
    [(61, 333), (443, 711), (823, 1088), (1204, 1468)],
    [(65, 333), (446, 712), (826, 1091), (1205, 1471)],
    [(64, 333), (445, 713), (825, 1091), (1206, 1472)],
]
SCALE = 0.074           # ~20 px de large : un peu plus d'une case
OUTLINE = (34, 16, 6, 255)
DARK = (52, 26, 10)


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def reduce(im):
    w, h = im.size
    tw, th = max(1, round(w * SCALE)), max(1, round(h * SCALE))
    bx, by = w / tw, h / th
    src = im.load()
    cells = {}
    for y in range(th):
        for x in range(tw):
            tot = opaque = dark = 0
            acc = [0, 0, 0]
            for yy in range(int(y * by), max(int(y * by) + 1, int((y + 1) * by)), 2):
                for xx in range(int(x * bx), max(int(x * bx) + 1, int((x + 1) * bx)), 2):
                    r, g, b, a = src[min(xx, w - 1), min(yy, h - 1)]
                    tot += 1
                    if a < 128:
                        continue
                    opaque += 1
                    if lum((r, g, b)) < 40:
                        dark += 1
                    else:
                        acc[0] += r; acc[1] += g; acc[2] += b
            if tot == 0 or opaque / tot < 0.4:
                continue
            body = opaque - dark
            cells[(x, y)] = "D" if dark / opaque > 0.4 or body == 0 else (acc[0] / body, acc[1] / body, acc[2] / body)
    return tw, th, cells


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    reduced, bodies = [], []
    for r, (y0, y1) in enumerate(ROWS):
        for (x0, x1) in COLS[r]:
            im = sheet.crop((x0, y0, x1 + 1, y1 + 1))
            a = im.split()[3].point(lambda v: 255 if v >= 128 else 0)
            im.putalpha(a)
            im = im.crop(im.getbbox())
            red = reduce(im)
            reduced.append(red)
            bodies += [c for c in red[2].values() if c != "D"]
    pal_img = Image.new("RGB", (len(bodies), 1))
    pal_img.putdata([tuple(int(v) for v in c) for c in bodies])
    p = pal_img.quantize(colors=10, method=Image.Quantize.MEDIANCUT).getpalette()[:30]
    pal = [tuple(p[k:k + 3]) for k in range(0, 30, 3)]

    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))

    sprites = []
    for tw, th, cells in reduced:
        out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
        op = out.load()
        for (x, y), c in cells.items():
            op[x + 1, y + 1] = (DARK if c == "D" else nearest(c)) + (255,)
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
        sprites.append(out)
    cw = max(s.width for s in sprites)
    ch = max(s.height for s in sprites)
    out = Image.new("RGBA", (cw * len(sprites), ch), (0, 0, 0, 0))
    for i, s in enumerate(sprites):
        out.paste(s, (i * cw + (cw - s.width) // 2, ch - s.height))
    out.save("assets/gfx/chest_treasure.png")
    print("planche", out.size, "case", cw, ch)
