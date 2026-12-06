# _sources/bridge/make_bridge.py — Pont de corde en bois animé (planche du développeur, 3×4 images)
# converti en pixel art 16 bits, toutes les images à la même échelle et au même cadrage.
# Ordre : 1 au repos, 2–8 le pont tangue (le chat marche dessus), 9–12 il se stabilise.
# Le fond gris de la planche est retiré, ainsi que les traits de mouvement et d'impact (illisibles
# à cette taille : le balancement des planches suffit).
# Usage (depuis la racine du projet) : python3 _sources/bridge/make_bridge.py
# Sortie : assets/gfx/bridge_jungle.png (12 images en une rangée, cases de même taille).
import sys
sys.path.insert(0, "_sources/items")
import make_chest as mc
from PIL import Image

SRC = "_sources/bridge/bridge_sheet.png"
CELL_W, CELL_H = 384, 341          # grille de la planche (3 rangées × 4 colonnes)
BG = (51, 52, 53)
mc.SCALE = 0.19                    # planches ≈ 32 px de large : 2 cases de passage
mc.OUTLINE = (22, 18, 12, 255)
mc.DARK = (40, 28, 18)


def is_wood(r, g, b):
    return r > 120 and r > g + 25 and g > b + 15


def is_mark(r, g, b):
    """Traits de mouvement / d'impact : gris clair presque neutre."""
    return max(r, g, b) - min(r, g, b) < 24 and (r + g + b) / 3 > 150


def frame(sheet, col, row):
    cell = sheet.crop((col * CELL_W, row * CELL_H, (col + 1) * CELL_W, (row + 1) * CELL_H))
    px = cell.load()
    W, H = cell.size
    xs, ys = [], []
    for y in range(H):
        for x in range(W):
            if is_wood(*px[x, y][:3]):
                xs.append(x); ys.append(y)
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    op = out.load()
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y][:3]
            if abs(r - BG[0]) + abs(g - BG[1]) + abs(b - BG[2]) < 30:
                continue                                  # fond
            outside = x < x0 - 2 or x > x1 + 2 or y < y0 - 2
            if outside and is_mark(r, g, b):
                continue                                  # traits de mouvement
            if y < y0 - 3:
                continue                                  # traits d'impact au-dessus des poteaux
            op[x, y] = (r, g, b, 255)
    # Ne garder que la plus grande zone (les bouts de traits isolés disparaissent)
    seen = set()
    best = []
    for sy in range(H):
        for sx in range(W):
            if op[sx, sy][3] and (sx, sy) not in seen:
                comp, stack = [], [(sx, sy)]
                seen.add((sx, sy))
                while stack:
                    x, y = stack.pop()
                    comp.append((x, y))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and op[nx, ny][3]:
                            seen.add((nx, ny)); stack.append((nx, ny))
                if len(comp) > len(best):
                    best = comp
    keep = set(best)
    for y in range(H):
        for x in range(W):
            if op[x, y][3] and (x, y) not in keep:
                op[x, y] = (0, 0, 0, 0)
    # Cadrage fixe autour du bois (poteaux + planches) : aucune image ne « saute »
    cx = (x0 + x1) // 2
    return out.crop((cx - 170, y0 - 4, cx + 170, y0 - 4 + 272))


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    reduced, bodies = [], []
    for row in range(3):
        for col in range(4):
            red = mc.reduce(frame(sheet, col, row))
            reduced.append(red)
            bodies += [c for c in red[2].values() if c != "D"]
    pal_img = Image.new("RGB", (len(bodies), 1))
    pal_img.putdata([tuple(int(v) for v in c) for c in bodies])
    n = 14
    p = pal_img.quantize(colors=n, method=Image.Quantize.MEDIANCUT).getpalette()[:3 * n]
    pal = [tuple(p[k:k + 3]) for k in range(0, 3 * n, 3)]

    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))

    sprites = []
    for tw, th, cells in reduced:
        out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
        op = out.load()
        for (x, y), c in cells.items():
            op[x + 1, y + 1] = (mc.DARK if c == "D" else nearest(c)) + (255,)
        W, H = out.size
        solid = [[op[x, y][3] > 0 for x in range(W)] for y in range(H)]
        for y in range(H):
            for x in range(W):
                if not solid[y][x]:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < W and 0 <= ny < H and solid[ny][nx]:
                            op[x, y] = mc.OUTLINE
                            break
        sprites.append(out)
    cw = max(s.width for s in sprites)
    ch = max(s.height for s in sprites)
    out = Image.new("RGBA", (cw * len(sprites), ch), (0, 0, 0, 0))
    for i, s in enumerate(sprites):
        out.paste(s, (i * cw, 0))
    out.save("assets/gfx/bridge_jungle.png")
    print("planche", out.size, "case", cw, ch)
