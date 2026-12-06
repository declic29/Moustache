# _sources/collapse/make_collapse.py — Éboulement rocheux animé (planche du développeur, 3×6 images)
# converti en pixel art 16 bits, toutes les images à la même échelle, sol aligné en bas.
# Ordre : 1 tas de rochers, 2–3 il se fissure, 4–6 les rochers tombent, 7–12 nuage de poussière,
# 13–18 la poussière se dissipe et laisse quelques pierres.
# La poussière de la planche est semi-transparente : on garde 2 niveaux d'opacité (voilé / plein)
# pour qu'elle reste légère à l'écran.
# Usage (depuis la racine du projet) : python3 _sources/collapse/make_collapse.py
# Sortie : assets/gfx/rock_collapse.png (18 images en une rangée, cases de même taille).
from PIL import Image

SRC = "_sources/collapse/rock_collapse_sheet.png"
CELL_W = 256
ROWS = [(0, 335), (335, 680), (680, 1024)]
SCALE = 0.12
OUTLINE = (34, 26, 22)
DARK = (46, 36, 30)


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def reduce(im):
    """Réduction par blocs : moyenne pondérée par l'opacité, traits sombres gardés."""
    w, h = im.size
    tw, th = max(1, round(w * SCALE)), max(1, round(h * SCALE))
    bx, by = w / tw, h / th
    src = im.load()
    cells = {}
    for y in range(th):
        for x in range(tw):
            tot = 0
            asum = 0
            dark = 0
            acc = [0.0, 0.0, 0.0]
            for yy in range(int(y * by), max(int(y * by) + 1, int((y + 1) * by))):
                for xx in range(int(x * bx), max(int(x * bx) + 1, int((x + 1) * bx))):
                    r, g, b, a = src[min(xx, w - 1), min(yy, h - 1)]
                    tot += 1
                    if a < 20:
                        continue
                    asum += a
                    if a > 150 and lum((r, g, b)) < 45:
                        dark += 1
                    acc[0] += r * a; acc[1] += g * a; acc[2] += b * a
            if tot == 0:
                continue
            mean_a = asum / tot
            if mean_a < 45:
                continue
            if dark / tot > 0.3:
                cells[(x, y)] = ("D", 255)
            else:
                c = (acc[0] / asum, acc[1] / asum, acc[2] / asum)
                cells[(x, y)] = (c, 255 if mean_a > 165 else 150)
    return tw, th, cells


def cell_image(sheet, col, row):
    y0, y1 = ROWS[row]
    im = sheet.crop((col * CELL_W, y0, (col + 1) * CELL_W, y1))
    bb = im.split()[3].point(lambda v: 255 if v >= 60 else 0).getbbox()
    # cadrage horizontal fixe (la case de la grille) ; en bas : le sol de cette image
    return im.crop((0, 0, CELL_W, bb[3] + 1))


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    reduced, colors = [], []
    for row in range(3):
        for col in range(6):
            red = reduce(cell_image(sheet, col, row))
            reduced.append(red)
            colors += [c for c, a in red[2].values() if c != "D"]
    img = Image.new("RGB", (len(colors), 1))
    img.putdata([tuple(int(v) for v in c) for c in colors])
    n = 14
    p = img.quantize(colors=n, method=Image.Quantize.MEDIANCUT).getpalette()[:3 * n]
    pal = [tuple(p[k:k + 3]) for k in range(0, 3 * n, 3)]
    # verts des feuillages ajoutés à la main (minoritaires : la palette médiane les perdait)
    pal += [(64, 120, 36), (110, 168, 52), (160, 200, 70)]

    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))

    sprites = []
    for tw, th, cells in reduced:
        out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
        op = out.load()
        for (x, y), (c, a) in cells.items():
            op[x + 1, y + 1] = (DARK if c == "D" else nearest(c)) + (a,)
        # contour sombre autour des parties pleines seulement (rochers, sol), pas de la poussière voilée
        W, H = out.size
        full = [[op[x, y][3] == 255 for x in range(W)] for y in range(H)]
        for y in range(H):
            for x in range(W):
                if op[x, y][3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < W and 0 <= ny < H and full[ny][nx] and op[nx, ny][:3] != DARK:
                            op[x, y] = OUTLINE + (255,)
                            break
        sprites.append(out)
    cw = max(s.width for s in sprites)
    ch = max(s.height for s in sprites)
    out = Image.new("RGBA", (cw * len(sprites), ch), (0, 0, 0, 0))
    for i, s in enumerate(sprites):
        out.paste(s, (i * cw + (cw - s.width) // 2, ch - s.height))
    out.save("assets/gfx/rock_collapse.png")
    print("planche", out.size, "case", cw, ch)
