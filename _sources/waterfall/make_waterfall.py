# _sources/waterfall/make_waterfall.py — Cascade animée (pixel art du développeur, 5 images 404×640).
# La scène est vue de côté : on garde le cœur de l'image (bouche de grotte, cascade, écume), réduit à
# l'échelle du jeu, posé contre le mur du haut d'une salle. Pour l'accorder à la jungle (retour du
# développeur le 04/12/2026) : les roches bleu nuit de la grotte prennent les tons de pierre moussue
# du décor, et un encadrement de rochers couverts de mousse entoure la voûte et le bassin.
# Usage (depuis la racine du projet) : python3 _sources/waterfall/make_waterfall.py
# Sortie : assets/gfx/waterfall.png (5 images côte à côte).
import random
from PIL import Image

SRC = "_sources/waterfall/waterfall_spritesheet.png"
FRAMES = 5
CROP = (40, 150, 330, 640)   # zone gardée dans chaque image (x0, y0, x1, y1)
TARGET_W = 48                # largeur de la cascade : 3 cases
COLORS = 20
MARGIN = 9                   # épaisseur de l'encadrement de rochers (côtés et voûte)
BASE = 6                     # rochers du bassin qui débordent sur le sol

# Pierre moussue de la jungle (du plus sombre au plus clair) et mousse
STONE = [(22, 26, 20), (38, 44, 32), (58, 64, 46), (82, 88, 64), (110, 116, 84), (140, 146, 106)]
MOSS = [(46, 78, 30), (70, 110, 40), (104, 146, 56)]
OUTLINE = (14, 18, 12, 255)


def is_water(r, g, b):
    return b > 120 and g > 100 and g > r + 25


def recolor_rock(r, g, b):
    l = 0.299 * r + 0.587 * g + 0.114 * b
    k = min(len(STONE) - 1, int(l / 22))
    return STONE[k]


sheet = Image.open(SRC).convert("RGBA")
fw = sheet.width // FRAMES
frames = []
for i in range(FRAMES):
    f = sheet.crop((i * fw + CROP[0], CROP[1], i * fw + CROP[2], CROP[3]))
    w, h = f.size
    frames.append(f.resize((TARGET_W, round(h * TARGET_W / w)), Image.BOX))
strip = Image.new("RGBA", (frames[0].width * FRAMES, frames[0].height))
for i, f in enumerate(frames):
    strip.paste(f, (i * f.width, 0))
q = strip.convert("RGB").quantize(colors=COLORS, method=Image.Quantize.MEDIANCUT).convert("RGB")
cw, ch = frames[0].size
r_arch = cw / 2


def inside(x, y):
    if x < 0 or x >= cw or y >= ch:
        return False
    if y >= r_arch:
        return True
    dx, dy = x + 0.5 - r_arch, y + 0.5 - r_arch
    return dx * dx + dy * dy <= r_arch * r_arch


# Encadrement de rochers (même pour les 5 images : dessiné une fois)
W, H = cw + 2 * MARGIN, ch + MARGIN + BASE
frame = Image.new("RGBA", (W, H), (0, 0, 0, 0))
fp = frame.load()
rnd = random.Random(7)
stones = []
# le long de la voûte et des côtés, juste à l'extérieur de l'ouverture
for k in range(46):
    t = k / 45
    if t < 0.62:  # voûte : demi-cercle
        import math
        a = math.pi * (1 - t / 0.62)
        cx = MARGIN + r_arch + math.cos(a) * (r_arch + 3)
        cy = MARGIN + r_arch - math.sin(a) * (r_arch + 3)
        stones.append((cx, cy, rnd.uniform(3.2, 5.2)))
    else:         # côtés, jusqu'au sol
        s = (t - 0.62) / 0.38
        y = MARGIN + r_arch + s * (ch - r_arch)
        stones.append((MARGIN - 3 + rnd.uniform(-1, 1), y, rnd.uniform(3.5, 5.5)))
        stones.append((MARGIN + cw + 2 + rnd.uniform(-1, 1), y, rnd.uniform(3.5, 5.5)))
# bassin : rochers posés au pied, de part et d'autre de l'écume
for k in range(7):
    stones.append((MARGIN + rnd.uniform(-4, 10), H - BASE + rnd.uniform(-1, 3), rnd.uniform(3, 5)))
    stones.append((MARGIN + cw + rnd.uniform(-10, 4), H - BASE + rnd.uniform(-1, 3), rnd.uniform(3, 5)))
for cx, cy, rad in stones:
    for y in range(int(cy - rad - 1), int(cy + rad + 2)):
        for x in range(int(cx - rad - 1), int(cx + rad + 2)):
            if 0 <= x < W and 0 <= y < H:
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                d = (dx * dx) / (rad * rad) + (dy * dy) / ((rad * 0.85) ** 2)
                if d <= 1:
                    # lumière en haut à gauche
                    shade = 3 - (dx + dy) / rad * 1.4 + rnd.uniform(-0.4, 0.4)
                    c = STONE[max(1, min(5, int(shade)))]
                    if dy < -rad * 0.35 and rnd.random() < 0.55:
                        c = MOSS[rnd.randrange(3)]
                    fp[x, y] = c + (255,)
# contour sombre de l'encadrement
solid = [[fp[x, y][3] > 0 for x in range(W)] for y in range(H)]
for y in range(H):
    for x in range(W):
        if not solid[y][x]:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and solid[ny][nx]:
                    fp[x, y] = OUTLINE
                    break

out = Image.new("RGBA", (W * FRAMES, H), (0, 0, 0, 0))
op = out.load()
qp = q.load()
for i in range(FRAMES):
    # cascade (roches recolorées), puis encadrement par-dessus
    for y in range(ch):
        for x in range(cw):
            if inside(x, y):
                r, g, b = qp[i * cw + x, y]
                c = (r, g, b) if is_water(r, g, b) or (r > 180 and g > 180 and b > 180) else recolor_rock(r, g, b)
                op[i * W + MARGIN + x, MARGIN + y] = c + (255,)
    for y in range(H):
        for x in range(W):
            if fp[x, y][3] > 0:
                op[i * W + x, y] = fp[x, y]
out.save("assets/gfx/waterfall.png")
print("cascade", out.size, "image", (W, H))
