# _sources/creatures/make_snake.py — Serpent de la jungle (planche du développeur, 6 rangées d'animation)
# découpé et converti en pixel art 16 bits, toutes les images à la même échelle.
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_snake.py
# Sorties : assets/gfx/snake_jungle.png (une rangée par animation, cases de même taille, pied en bas
# au centre) et data/creatures/snake_layout.lua (taille des cases, nombre d'images par animation).
from PIL import Image

SRC = "_sources/creatures/snake_sheet.png"
SCALE = 0.165          # échelle commune : un serpent enroulé fait ~22 px, en mouvement ~38 px de long
OUTLINE = (20, 34, 8, 255)

# Images de chaque rangée (x0, x1) et bornes verticales ; rangée 2 : images collées, séparées à la main
ROWS = {
    "idle":    ((8, 156),    [(110, 253), (284, 425), (460, 578), (627, 744), (792, 909), (955, 1073), (1117, 1246), (1291, 1412)]),
    "slither": ((199, 288),  [(18, 266), (283, 495), (498, 711), (715, 945), (945, 1165), (1165, 1374), (1383, 1518)]),
    "slither2": ((335, 439), [(12, 231), (264, 471), (487, 711), (714, 923), (932, 1127), (1149, 1333), (1341, 1518)]),
    "turn":    ((486, 647),  [(79, 170), (299, 390), (511, 598), (700, 795), (921, 1004), (1146, 1225), (1336, 1446)]),
    "coil":    ((681, 824),  [(44, 180), (268, 398), (489, 615), (704, 813), (898, 1042), (1113, 1245), (1326, 1462)]),
    "bite":    ((865, 1002), [(40, 176), (265, 395), (473, 608), (684, 823)]),
    "sleep":   ((865, 1002), [(894, 1048), (1107, 1254), (1329, 1467)]),
}
ORDER = ["idle", "slither", "slither2", "turn", "coil", "bite", "sleep"]


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def reduce(im):
    """Réduction par blocs : contours sombres et blanc des yeux gardés, le reste en moyenne."""
    w, h = im.size
    tw, th = max(1, round(w * SCALE)), max(1, round(h * SCALE))
    bx, by = w / tw, h / th
    src = im.load()
    cells = {}
    for y in range(th):
        for x in range(tw):
            tot = opaque = dark = white = 0
            acc = [0, 0, 0]
            for yy in range(int(y * by), max(int(y * by) + 1, int((y + 1) * by))):
                for xx in range(int(x * bx), max(int(x * bx) + 1, int((x + 1) * bx))):
                    r, g, b, a = src[min(xx, w - 1), min(yy, h - 1)]
                    tot += 1
                    if a < 128:
                        continue
                    opaque += 1
                    if lum((r, g, b)) < 45:
                        dark += 1
                    elif r > 225 and g > 225 and b > 205:
                        white += 1
                    else:
                        acc[0] += r; acc[1] += g; acc[2] += b
            if tot == 0 or opaque / tot < 0.4:
                continue
            body = opaque - dark - white
            if dark / opaque > 0.33:
                cells[(x, y)] = "D"
            elif white / opaque > 0.4:
                cells[(x, y)] = "W"
            elif body > 0:
                cells[(x, y)] = (acc[0] / body, acc[1] / body, acc[2] / body)
            else:
                cells[(x, y)] = "D"
    return tw, th, cells


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    reduced = {}
    bodies = []
    for name in ORDER:
        (y0, y1), frames = ROWS[name]
        reduced[name] = []
        for (x0, x1) in frames:
            im = sheet.crop((x0, y0, x1 + 1, y1 + 1))
            im = im.crop(im.getbbox())
            r = reduce(im)
            reduced[name].append(r)
            bodies += [c for c in r[2].values() if isinstance(c, tuple)]
    pal_img = Image.new("RGB", (len(bodies), 1))
    pal_img.putdata([tuple(int(v) for v in c) for c in bodies])
    p = pal_img.quantize(colors=12, method=Image.Quantize.MEDIANCUT).getpalette()[:36]
    pal = [tuple(p[k:k + 3]) for k in range(0, 36, 3)]

    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))

    sprites = {}
    for name in ORDER:
        sprites[name] = []
        for tw, th, cells in reduced[name]:
            out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
            op = out.load()
            for (x, y), c in cells.items():
                col = (36, 52, 14) if c == "D" else (246, 246, 236) if c == "W" else nearest(c)
                op[x + 1, y + 1] = col + (255,)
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
            sprites[name].append(out)
    cw = max(s.width for n in ORDER for s in sprites[n])
    ch = max(s.height for n in ORDER for s in sprites[n])
    ncol = max(len(sprites[n]) for n in ORDER)
    out = Image.new("RGBA", (cw * ncol, ch * len(ORDER)), (0, 0, 0, 0))
    for row, name in enumerate(ORDER):
        for col, s in enumerate(sprites[name]):
            # pied en bas, tête à droite : le corps est aligné à droite de la case (tête au centre-droit)
            out.paste(s, (col * cw + (cw - s.width) // 2, row * ch + (ch - s.height)))
    out.save("assets/gfx/snake_jungle.png")
    lines = ["-- data/creatures/snake_layout.lua — généré par _sources/creatures/make_snake.py : ne pas modifier.",
             "return {", f"  cell_w = {cw}, cell_h = {ch},", "  rows = {"]
    for row, name in enumerate(ORDER):
        lines.append(f'    {name} = {{ row = {row}, frames = {len(sprites[name])} }},')
    lines += ["  },", "}"]
    import os
    os.makedirs("data/creatures", exist_ok=True)
    open("data/creatures/snake_layout.lua", "w").write("\n".join(lines) + "\n")
    print("planche", out.size, "case", cw, ch)
