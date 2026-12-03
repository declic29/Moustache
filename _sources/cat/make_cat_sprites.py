# _sources/cat/make_cat_sprites.py — Chat aventurier : conversion des rendus 3D (256×256, 8 images
# par direction) en pixel art d'environ 32 px de haut, palette réduite, contour sombre, puis ajout
# d'un sac à dos d'aventurier dessiné en pixel art. Génère assets/gfx/cat_walk_*.png et cat_idle_*.png.
# Usage (depuis la racine du projet) : python3 _sources/cat/make_cat_sprites.py
from PIL import Image, ImageSequence
import sys, colorsys, pickle
TARGET_H = 32
s = TARGET_H / 224.0
CW, CH = round(256 * s), round(240 * s)
B = 1 / s  # taille d'un bloc source (px)

OUTLINE = (74, 40, 18)
PUPIL = (38, 24, 20)
EYE = (250, 246, 232)
STRIPE = (178, 92, 18)
BODY = [(252, 222, 140), (248, 204, 96), (242, 186, 62), (228, 160, 38), (204, 128, 20), (160, 88, 12)]

def classify(p):
    r, g, b = [c / 255 for c in p]
    h, l, sat = colorsys.rgb_to_hls(r, g, b)
    if l < 0.22: return 'dark'
    if l > 0.80 and sat < 0.55: return 'white'
    if 0.02 < h < 0.11 and sat > 0.55 and l < 0.42: return 'stripe'
    return 'body'

def nearest(c, pal):
    return min(pal, key=lambda q: (q[0]-c[0])**2 + (q[1]-c[1])**2 + (q[2]-c[2])**2)

def pixelize(f):
    src = f.load()
    out = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    dst = out.load()
    for ty in range(CH):
        for tx in range(CW):
            x0, x1 = int(tx * B), max(int(tx * B) + 1, int((tx + 1) * B))
            y0, y1 = int(ty * B), max(int(ty * B) + 1, int((ty + 1) * B))
            n = alpha_n = 0
            counts = {'dark': 0, 'white': 0, 'stripe': 0, 'body': 0}
            acc = [0, 0, 0]
            for y in range(y0, min(y1, 256)):
                for x in range(x0, min(x1, 256)):
                    p = src[x, y]
                    n += 1
                    if p[3] > 128:
                        alpha_n += 1
                        k = classify(p[:3])
                        counts[k] += 1
                        if k == 'body':
                            acc[0] += p[0]; acc[1] += p[1]; acc[2] += p[2]
            if n == 0 or alpha_n < n * 0.45:
                continue
            if counts['dark'] > alpha_n * 0.13: c = PUPIL
            elif counts['white'] > alpha_n * 0.30: c = EYE
            elif counts['stripe'] > alpha_n * 0.30: c = STRIPE
            elif counts['body'] > 0:
                nb = counts['body']; c = nearest((acc[0] / nb, acc[1] / nb, acc[2] / nb), BODY)
            else: c = OUTLINE
            dst[tx, ty] = c + (255,)
    # contour extérieur
    edge = []
    for y in range(CH):
        for x in range(CW):
            if dst[x, y][3] == 0:
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    X, Y = x + dx, y + dy
                    if 0 <= X < CW and 0 <= Y < CH and dst[X, Y][3] == 255:
                        edge.append((x, y)); break
    for x, y in edge: dst[x, y] = OUTLINE + (255,)
    return out


P = {'O': (60, 34, 18), 'L': (139, 84, 44), 'D': (92, 52, 28), 'H': (182, 120, 68),
     'Y': (232, 190, 90), 'R': (168, 52, 40), 'r': (120, 34, 28)}
BACK = [
    "..OOOOOOO..",
    ".ORRRRRRRO.",
    ".OrRrRrRrO.",
    "..OOOOOOO..",
    ".OHHHHHHHO.",
    "OLHLLLLLHLO",
    "OLLDDYDDLLO",
    "OLLLLYLLLLO",
    "OLDLLLLLDLO",
    "OLDLLLLLDLO",
    "OLLLLLLLLLO",
    "ODLLLLLLLDO",
    ".OOOOOOOOO.",
]
SIDE = [  # sac vu de profil, sur le dos d'un chat tourné vers la droite
    ".OOOO.",
    "ORRRRO",
    "OrRrRO",
    ".OOOO.",
    "OHHLLO",
    "OHLLDO",
    "OLLYDO",
    "OLLLDO",
    "OLLLDO",
    "OLLLDO",
    "ODLLDO",
    ".OOOO.",
]

def paste(img, grid, ox, oy, mirror=False):
    px = img.load()
    for y, row in enumerate(grid):
        if mirror: row = row[::-1]
        for x, ch in enumerate(row):
            if ch != '.':
                X, Y = ox + x, oy + y
                if 0 <= X < img.width and 0 <= Y < img.height:
                    px[X, Y] = P[ch] + (255,)

def opaque(img, x, y):
    return 0 <= x < img.width and 0 <= y < img.height and img.getpixel((x, y))[3] == 255

def runs(img, y):
    out, x = [], 0
    while x < img.width:
        if opaque(img, x, y):
            s = x
            while x < img.width and opaque(img, x, y): x += 1
            out.append((s, x - 1))
        else:
            x += 1
    return out

def metrics(img):
    rows = [y for y in range(img.height) if any(opaque(img, x, y) for x in range(img.width))]
    top, bottom = rows[0], rows[-1]
    centers = []
    for y in range(top + 5, top + 10):  # bande de la tête : la plus longue suite de pixels
        r = runs(img, y)
        if r:
            s, e = max(r, key=lambda t: t[1] - t[0])
            centers.append((s + e) / 2)
    return top, bottom, sum(centers) / len(centers)

def body_run(img, y, cx):
    for s, e in runs(img, y):
        if s - 1 <= cx <= e + 1: return s, e
    r = runs(img, y)
    return min(r, key=lambda t: abs((t[0] + t[1]) / 2 - cx)) if r else (int(cx) - 3, int(cx) + 3)

def add_pack(img, view):
    top, bottom, cx = metrics(img)
    h = bottom - top
    out = Image.new('RGBA', img.size, (0, 0, 0, 0))
    if view == 'up':
        out.alpha_composite(img)
        paste(out, BACK, round(cx - 5), top + round(h * 0.36))
    elif view == 'down':
        # le sac dépasse derrière les épaules, les sangles passent devant
        paste(out, BACK, round(cx - 5), top + round(h * 0.36))
        out.alpha_composite(img)
        y0 = top + round(h * 0.42)
        for dy in range(6):
            for sx in (round(cx) - 3, round(cx) + 2):
                if opaque(img, sx, y0 + dy):
                    out.putpixel((sx, y0 + dy), P['O'] + (255,))
                if opaque(img, sx + 1, y0 + dy):
                    out.putpixel((sx + 1, y0 + dy), P['L'] + (255,))
        for sx in (round(cx) - 3, round(cx) + 2):
            if opaque(img, sx, y0 + 3): out.putpixel((sx, y0 + 3), P['Y'] + (255,))
    else:
        out.alpha_composite(img)
        y0 = top + round(h * 0.36)
        s, e = body_run(img, y0 + 6, cx)
        if view == 'right':
            paste(out, SIDE, s - 3, y0)
        else:
            paste(out, SIDE, e - 2, y0, mirror=True)
    return out


SOURCES = {'right': 'walk_right.apng', 'left': 'walk_left.apng', 'down': 'walk_down.apng', 'up': 'walk_up.apng'}

if __name__ == '__main__':
    for d, name in SOURCES.items():
        im = Image.open('_sources/cat/' + name)
        frames = [add_pack(pixelize(fr.convert('RGBA')), d) for fr in ImageSequence.Iterator(im)]
        W, H = frames[0].size
        sheet = Image.new('RGBA', (W * len(frames), H), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            sheet.alpha_composite(f, (i * W, 0))
        sheet.save('assets/gfx/cat_walk_%s.png' % d)
        # Image de repos : jambes les plus réunies
        def lower_width(f):
            t, b, _ = metrics(f)
            xs = [x for y in range((t + b) // 2, b + 1) for x in range(f.width) if opaque(f, x, y)]
            return max(xs) - min(xs)
        idle = min(range(len(frames)), key=lambda i: (lower_width(frames[i]), i))
        frames[idle].save('assets/gfx/cat_idle_%s.png' % d)
        print(d, 'images', len(frames), 'repos', idle)
