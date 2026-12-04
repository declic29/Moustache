# _sources/props/make_props.py — Éléments de décor (planche du développeur « Megaprops_furniture_7 »)
# découpés et convertis en pixel art 16 bits.
# Usage (depuis la racine du projet) : python3 _sources/props/make_props.py
# Sortie : assets/gfx/props_jungle.png (planche d'images de même taille) et data/props_layout.lua
# (position, taille et point d'ancrage de chaque objet dans la planche, généré automatiquement).
from PIL import Image

SRC = "_sources/props/Megaprops_furniture_7.png"
GRID = 5
OUTLINE = (40, 24, 14, 255)
DARK = (58, 36, 22)

# Ordre de la planche (rangée par rangée) : nom, hauteur visée en pixels du jeu (cases de 16 px)
PROPS = [
    ("barrel_cloth", 18), ("stone_pillar", 24), ("stone_lantern", 22), ("fireplace", 24), ("lantern_tower", 26),
    ("bench", 12), ("post", 26), ("stove", 20), ("lantern_round", 22), ("lantern_pair", 22),
    ("lantern_small", 17), ("lantern_drum", 17), ("lantern_candle", 18), ("lantern_big", 22), ("lantern_hood", 18),
    ("sack_crate", 18), ("lamp_post", 28), ("lamp_post_small", 28), ("stone_door", 28), ("wood_door", 28),
    ("boarded_window", 28), ("lantern_box", 26), ("plant_pot", 22), ("chalice", 18), ("plant_small", 16),
]


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def pixelize(im, target_h):
    w, h = im.size
    th = target_h - 2
    bs = h / th
    tw = max(1, round(w / bs))
    src = im.load()
    cells = {}
    bodies = []
    for by in range(th):
        for bx in range(tw):
            xa, xb = int(bx * bs), max(int(bx * bs) + 1, int((bx + 1) * bs))
            ya, yb = int(by * bs), max(int(by * bs) + 1, int((by + 1) * bs))
            tot = opaque = dark = green = 0
            acc = [0, 0, 0]
            gacc = [0, 0, 0]
            step = max(1, int(bs / 6))
            for y in range(ya, min(yb, h), step):
                for x in range(xa, min(xb, w), step):
                    r, g, b, a = src[x, y]
                    tot += 1
                    if a < 128:
                        continue
                    opaque += 1
                    if lum((r, g, b)) < 48:
                        dark += 1
                    else:
                        acc[0] += r; acc[1] += g; acc[2] += b
                        if g > r + 12 and g > b + 12:  # feuillage
                            green += 1
                            gacc[0] += r; gacc[1] += g; gacc[2] += b
            if tot == 0 or opaque / tot < 0.45:
                continue
            body = opaque - dark
            if green / opaque > 0.25:  # les feuilles fines gardent leur couleur
                c = (gacc[0] / green, gacc[1] / green, gacc[2] / green)
                cells[(bx, by)] = c
                bodies.append(c)
            elif dark / opaque > 0.35 or body == 0:
                cells[(bx, by)] = DARK
            else:
                c = (acc[0] / body, acc[1] / body, acc[2] / body)
                cells[(bx, by)] = c
                bodies.append(c)
    return tw, th, cells, bodies


def finish(tw, th, cells, pal):
    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))
    out = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
    op = out.load()
    for (x, y), c in cells.items():
        op[x + 1, y + 1] = (DARK if c == DARK else nearest(c)) + (255,)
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
    sheet = Image.open(SRC).convert("RGBA")
    cell = sheet.width // GRID
    raw = []
    all_bodies = []
    for i, (name, th) in enumerate(PROPS):
        cx, cy = (i % GRID) * cell, (i // GRID) * cell
        im = sheet.crop((cx, cy, cx + cell, cy + cell))
        # alpha binaire avant découpe (les ombres très transparentes sont ignorées)
        a = im.split()[3].point(lambda v: 255 if v >= 128 else 0)
        im.putalpha(a)
        im = im.crop(im.getbbox())
        tw, th2, cells, bodies = pixelize(im, th)
        raw.append((name, tw, th2, cells))
        all_bodies += bodies
    # palette commune à toute la planche (cohérence des bois, pierres et flammes)
    pal_img = Image.new("RGB", (len(all_bodies), 1))
    pal_img.putdata([tuple(int(v) for v in c) for c in all_bodies])
    q = pal_img.quantize(colors=28, method=Image.Quantize.MEDIANCUT)
    p = q.getpalette()[:28 * 3]
    pal = [tuple(p[k:k + 3]) for k in range(0, len(p), 3)]
    # tons rares dans la planche, ajoutés à la main : feuillage et tissus clairs
    pal += [(64, 120, 48), (98, 160, 64), (150, 200, 90), (40, 84, 36), (228, 222, 204), (196, 186, 164)]
    sprites = [(name, finish(tw, th2, cells, pal)) for name, tw, th2, cells in raw]
    cw = max(s.width for _, s in sprites)
    ch = max(s.height for _, s in sprites)
    out = Image.new("RGBA", (cw * GRID, ch * GRID), (0, 0, 0, 0))
    lines = ["-- data/props_layout.lua — généré par _sources/props/make_props.py : ne pas modifier à la main.",
             "-- Pour chaque objet : rectangle dans assets/gfx/props_jungle.png (x, y, w, h).", "return {"]
    for i, (name, s) in enumerate(sprites):
        x = (i % GRID) * cw + (cw - s.width) // 2
        y = (i // GRID) * ch + (ch - s.height)
        out.paste(s, (x, y))
        lines.append(f'  {name} = {{ x = {x}, y = {y}, w = {s.width}, h = {s.height} }},')
    lines.append("}")
    out.save("assets/gfx/props_jungle.png")
    open("data/props_layout.lua", "w").write("\n".join(lines) + "\n")
    print("planche", out.size, "cellule", cw, ch)
