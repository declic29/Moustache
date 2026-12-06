# _sources/river/make_river.py — Rivière de la jungle et piranha (planche du développeur) convertis en
# pixel art 16 bits.
#   Rangée 1 de la planche : rivière animée (8 images ; la 8e est coupée par le bord : non utilisée).
#   Rangée 2 : piranha (1–2 nage, 3–5 bond, 6–8 bond au-dessus de la gerbe d'eau).
#   Rangée 3 : gerbe d'eau qui retombe (1–8, jusqu'aux derniers ronds dans l'eau).
# Usage (depuis la racine du projet) : python3 _sources/river/make_river.py
# Sorties :
#   assets/gfx/river_jungle.png : 7 images de 64×176 px en une rangée (eau ≈ 2 cases de large au milieu,
#     berges de part et d'autre). Les berges de l'image 1 sont reprises dans toutes les images : seule
#     l'eau bouge (pas de tremblement des rochers).
#   assets/gfx/piranha.png : 2 rangées de 8 cases de même taille, posées au pied de la case (surface de
#     l'eau) : rangée 1 piranha (hauteurs d'origine conservées : le bond monte), rangée 2 gerbe d'eau.
import sys
sys.path.insert(0, "_sources/items")
import make_chest as mc
from PIL import Image

SRC = "_sources/river/river_piranha_sheet.png"
RIVER_Y = (14, 453)
RIVER_X = [(19, 211), (231, 415), (433, 613), (631, 806), (826, 1004), (1024, 1200), (1221, 1395)]
FISH_Y = (508, 751)
FISH_X = [(43, 194), (250, 398), (440, 575), (620, 753), (816, 972), (1017, 1174), (1212, 1357), (1379, 1521)]
SPLASH_Y = (790, 936)
SPLASH_X = [(31, 192), (234, 393), (424, 585), (620, 787), (823, 988), (1024, 1175), (1212, 1355), (1391, 1511)]
RIVER_W, RIVER_H = 64, 176
FISH_SCALE = 0.15


def palette(colors, n):
    img = Image.new("RGB", (len(colors), 1))
    img.putdata([tuple(int(v) for v in c) for c in colors])
    p = img.quantize(colors=n, method=Image.Quantize.MEDIANCUT).getpalette()[:3 * n]
    return [tuple(p[k:k + 3]) for k in range(0, 3 * n, 3)]


def nearest(pal, c):
    return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))


def components(im):
    px = im.load()
    W, H = im.size
    seen, comps = set(), []
    for sy in range(H):
        for sx in range(W):
            if px[sx, sy][3] and (sx, sy) not in seen:
                comp, stack = [], [(sx, sy)]
                seen.add((sx, sy))
                while stack:
                    x, y = stack.pop()
                    comp.append((x, y))
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            nx, ny = x + dx, y + dy
                            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and px[nx, ny][3]:
                                seen.add((nx, ny)); stack.append((nx, ny))
                comps.append(comp)
    return comps


def keep_largest(im):
    comps = components(im)
    if not comps:
        return im
    best = set(max(comps, key=len))
    px = im.load()
    for c in comps:
        if len(c) < len(best):
            for (x, y) in c:
                px[x, y] = (0, 0, 0, 0)
    return im


def outline(out, color):
    op = out.load()
    W, H = out.size
    solid = [[op[x, y][3] > 0 for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if not solid[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and solid[ny][nx]:
                        op[x, y] = color
                        break


def binarize(im):
    a = im.split()[3].point(lambda v: 255 if v >= 128 else 0)
    im.putalpha(a)
    return im


def river(sheet):
    frames = []
    for (x0, x1) in RIVER_X:
        im = binarize(sheet.crop((x0, RIVER_Y[0], x1 + 1, RIVER_Y[1] + 1)))
        im = im.resize((RIVER_W * 4, RIVER_H * 4), Image.LANCZOS)     # même taille pour toutes les images
        im = binarize(im)
        mc.SCALE = 0.25
        frames.append(mc.reduce(im))
    colors = [c for f in frames for c in f[2].values() if c != "D"]
    # tons d'écume ajoutés à la main : la palette médiane les confondait avec le vert des berges
    pal = palette(colors, 18) + [(236, 250, 255), (182, 232, 248), (120, 206, 236)]
    imgs = []
    for tw, th, cells in frames:
        out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        op = out.load()
        for (x, y), c in cells.items():
            op[x, y] = ((34, 40, 30) if c == "D" else nearest(pal, c)) + (255,)
        imgs.append(out)

    def is_water(c):
        return c[3] > 0 and c[2] > c[0] + 30 and c[2] > 100

    base = imgs[0].load()
    for im in imgs[1:]:
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                if not is_water(base[x, y]):
                    px[x, y] = base[x, y]       # berges fixes
    sheet_out = Image.new("RGBA", (RIVER_W * len(imgs), RIVER_H), (0, 0, 0, 0))
    for i, im in enumerate(imgs):
        sheet_out.paste(im, (i * RIVER_W, 0))
    sheet_out.save("assets/gfx/river_jungle.png")
    print("rivière", sheet_out.size)


def sprites(sheet, xs, y0, y1, clean):
    reduced = []
    mc.SCALE = FISH_SCALE
    for i, (x0, x1) in enumerate(xs):
        im = binarize(sheet.crop((x0, y0, x1 + 1, y1 + 1)))
        if clean(i):
            im = keep_largest(im)        # traits de mouvement autour du poisson
        reduced.append(mc.reduce(im))
    return reduced


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    river(sheet)
    # Piranha : fenêtre verticale commune (les hauteurs du bond sont conservées) ;
    # gerbes : chaque image recadrée sur son contenu, posée en bas.
    fish = sprites(sheet, FISH_X, FISH_Y[0], FISH_Y[1], lambda i: i in (2, 3, 4))
    splash = []
    mc.SCALE = FISH_SCALE
    for (x0, x1) in SPLASH_X:
        im = binarize(sheet.crop((x0, SPLASH_Y[0], x1 + 1, SPLASH_Y[1] + 1)))
        im = im.crop(im.getbbox())
        splash.append(mc.reduce(im))
    colors = [c for f in fish + splash for c in f[2].values() if c != "D"]
    pal = palette(colors, 14)
    imgs = []
    for tw, th, cells in fish + splash:
        out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
        op = out.load()
        for (x, y), c in cells.items():
            op[x + 1, y + 1] = ((30, 26, 34) if c == "D" else nearest(pal, c)) + (255,)
        outline(out, (20, 22, 34, 255))
        imgs.append(out)
    # recadrage horizontal de chaque image sur son contenu (la hauteur reste celle de la fenêtre)
    trimmed = []
    for k, im in enumerate(imgs):
        bb = im.getbbox()
        if k < 8:
            trimmed.append(im.crop((bb[0], 0, bb[2], im.height)))
        else:
            trimmed.append(im.crop(bb))
    cw = max(im.width for im in trimmed)
    ch = max(im.height for im in trimmed)
    out = Image.new("RGBA", (cw * 8, ch * 2), (0, 0, 0, 0))
    for k, im in enumerate(trimmed):
        row, col = k // 8, k % 8
        out.paste(im, (col * cw + (cw - im.width) // 2, row * ch + ch - im.height))
    out.save("assets/gfx/piranha.png")
    print("piranha", out.size, "case", cw, ch)
