# _sources/items/make_key.py — Clé ancienne (pixel art du développeur, 59×31).
# Usage (depuis la racine du projet) : python3 _sources/items/make_key.py
# Sorties : assets/gfx/key_ancient.png (original, pour l'écran : compteur de clés, effets)
#           assets/gfx/key_ancient_small.png (réduite à ~30 px de large pour le sol du temple)
from PIL import Image

SRC = "_sources/items/key_2.png"
SMALL_W = 30
OUTLINE = (20, 16, 40, 255)

im = Image.open(SRC).convert("RGBA")
im = im.crop(im.getbbox())
im.save("assets/gfx/key_ancient.png")

# Palette d'origine (couleurs opaques)
palette = sorted({c[:3] for c in im.getdata() if c[3] > 0})

def nearest(c):
    return min(palette, key=lambda p: sum((a - b) ** 2 for a, b in zip(c, p)))

w, h = im.size
sw = SMALL_W - 2
sh = max(1, round(h * sw / w))
src = im.load()
small = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
sp = small.load()
bx, by = w / sw, h / sh
for y in range(sh):
    for x in range(sw):
        acc = [0, 0, 0]; n = opaque = 0; light = 0
        for yy in range(int(y * by), max(int(y * by) + 1, int((y + 1) * by))):
            for xx in range(int(x * bx), max(int(x * bx) + 1, int((x + 1) * bx))):
                r, g, b, a = src[min(xx, w - 1), min(yy, h - 1)]
                n += 1
                if a > 0 and (r + g + b) > 120:   # on ignore le contour noir d'origine
                    opaque += 1; acc[0] += r; acc[1] += g; acc[2] += b
                    light += 1
        if n and opaque / n >= 0.34:
            sp[x, y] = nearest((acc[0] / light, acc[1] / light, acc[2] / light)) + (255,)

out = Image.new("RGBA", (SMALL_W, sh + 2), (0, 0, 0, 0))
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
out.save("assets/gfx/key_ancient_small.png")
print("original", im.size, "petite", out.size)
