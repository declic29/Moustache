# _sources/portraits/make_portraits.py — Portraits du chat (rendus du développeur) en pixel art 16 bits.
# Usage (depuis la racine du projet) : python3 _sources/portraits/make_portraits.py
# Sortie : assets/gfx/cat_portraits.png — une rangée d'images carrées de SIZE px, dans l'ordre NAMES,
# et assets/gfx/portrait_frame.png — cadre décoratif (pierre cuivrée, coins dorés, rivets).
from PIL import Image

SRC = "_sources/portraits/"
NAMES = ["tongue", "giggle", "neutral", "surprized", "cross", "beg", "facepalm"]
SIZE = 48          # côté du portrait en pixels (affiché agrandi sans lissage)
OUTLINE = (74, 40, 18, 255)


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


DARK = (60, 30, 16)
PINK = (214, 110, 120)
WHITE = (246, 240, 230)


def portrait(name):
    """Réduction par blocs qui garde les traits fins : contours, pupilles, yeux fermés, langue, nez."""
    im = Image.open(SRC + name + ".png").convert("RGBA")
    w, h = im.size
    side = int(min(w, h) * 0.96)
    x0 = (w - side) // 2
    im = im.crop((x0, 0, x0 + side, side))
    n = SIZE - 2
    bs = side / n
    src = im.load()
    small = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sp = small.load()
    bodies = []  # couleurs de pelage à réduire en palette
    cells = {}
    for by in range(n):
        for bx in range(n):
            xa, xb = int(bx * bs), int((bx + 1) * bs)
            ya, yb = int(by * bs), int((by + 1) * bs)
            tot = opaque = dark = pink = white = 0
            acc = [0, 0, 0]
            for y in range(ya, yb, 2):
                for x in range(xa, xb, 2):
                    r, g, b, a = src[x, y]
                    tot += 1
                    if a < 128:
                        continue
                    opaque += 1
                    L = lum((r, g, b))
                    if L < 75:
                        dark += 1
                    elif r > 160 and r - g > 55 and b > 70 and g < 140:
                        pink += 1
                    elif r > 215 and g > 210 and b > 195:
                        white += 1
                    else:
                        acc[0] += r; acc[1] += g; acc[2] += b
            if tot == 0 or opaque / tot < 0.45:
                continue
            body = opaque - dark - pink - white
            if dark / opaque > 0.14:
                cells[(bx, by)] = DARK
            elif pink / opaque > 0.25:
                cells[(bx, by)] = PINK
            elif white / opaque > 0.40:
                cells[(bx, by)] = WHITE
            elif body > 0:
                c = (acc[0] / body, acc[1] / body, acc[2] / body)
                cells[(bx, by)] = c
                bodies.append(c)
            else:
                cells[(bx, by)] = WHITE if white >= pink else PINK
    # palette du pelage : 7 tons par médiane
    pal_img = Image.new("RGB", (len(bodies), 1))
    pal_img.putdata([tuple(int(v) for v in c) for c in bodies])
    pq = pal_img.quantize(colors=7, method=Image.Quantize.MEDIANCUT)
    palette = pq.getpalette()[:21]
    pal = [tuple(palette[i:i + 3]) for i in range(0, 21, 3)]

    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))

    for (bx, by), c in cells.items():
        if c in (DARK, PINK, WHITE):
            sp[bx, by] = c + (255,)
        else:
            sp[bx, by] = nearest(c) + (255,)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.paste(small, (1, 1))
    op = out.load()
    solid = [[op[x, y][3] > 0 for x in range(SIZE)] for y in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            if not solid[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < SIZE and 0 <= ny < SIZE and solid[ny][nx]:
                        op[x, y] = OUTLINE
                        break
    return out


def frame(inner=SIZE, border=5):
    """Cadre décoratif : bord de pierre cuivrée, liseré doré, coins ornés, fond sombre."""
    n = inner + border * 2
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    p = img.load()
    dark, stone, light, gold, gold_hi, bg = (74, 40, 26, 255), (166, 110, 80, 255), (214, 160, 120, 255), \
        (214, 150, 62, 255), (250, 210, 120, 255), (34, 26, 22, 235)
    for y in range(n):
        for x in range(n):
            d = min(x, y, n - 1 - x, n - 1 - y)
            if d == 0:
                c = dark
            elif d < border - 1:
                c = light if (x < y and x + y < n) or d == 1 and (y < n // 2) else stone
                if (x + y) % 6 == 0 and d == 2:
                    c = dark  # joints de pierre
            elif d == border - 1:
                c = gold
            else:
                c = bg
            p[x, y] = c
    # coins dorés (petits losanges) et rivets
    for (cx, cy) in ((2, 2), (n - 3, 2), (2, n - 3), (n - 3, n - 3)):
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            p[cx + dx, cy + dy] = gold
        p[cx, cy] = gold_hi
    for (cx, cy) in ((n // 2, 2), (n // 2, n - 3), (2, n // 2), (n - 3, n // 2)):
        p[cx, cy] = gold_hi
        p[cx + 1, cy] = dark
    return img


if __name__ == "__main__":
    sheet = Image.new("RGBA", (SIZE * len(NAMES), SIZE), (0, 0, 0, 0))
    for i, name in enumerate(NAMES):
        sheet.paste(portrait(name), (i * SIZE, 0))
    sheet.save("assets/gfx/cat_portraits.png")
    frame().save("assets/gfx/portrait_frame.png")
    print("ok", sheet.size)
