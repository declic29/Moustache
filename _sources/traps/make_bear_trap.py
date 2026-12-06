# _sources/traps/make_bear_trap.py — Piège à loup animé (planche du développeur, 3×4 images) converti en
# pixel art 16 bits, toutes les images à la même échelle, socle aligné en bas.
# Ordre : 1 ouvert, 2–4 fermeture, 5 claquement, 6–8 fermé, 9–12 réouverture.
# Usage (depuis la racine du projet) : python3 _sources/traps/make_bear_trap.py
# Sortie : assets/gfx/bear_trap.png (12 images en une rangée, cases de même taille).
import sys
sys.path.insert(0, "_sources/items")
import make_chest as mc
from PIL import Image

SRC = "_sources/traps/bear_trap_sheet.png"
ROWS = [(41, 318), (471, 613), (713, 944)]   # rangée 2 : sans les traits d'impact au-dessus
COLS = [
    [(26, 404), (456, 774), (833, 1142), (1208, 1516)],
    [(63, 377), (448, 764), (827, 1143), (1206, 1517)],
    [(52, 374), (439, 755), (818, 1135), (1189, 1530)],
]
mc.SCALE = 0.05            # ~18 px de large
mc.OUTLINE = (24, 18, 16, 255)
mc.DARK = (40, 34, 34)


def is_mark(r, g, b, a):
    """Traits d'impact gris clair autour des mâchoires (supprimés : illisibles à cette taille)."""
    return a > 0 and abs(r - g) < 18 and abs(g - b) < 22 and 120 < r < 200 and b > r - 10


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    reduced, bodies = [], []
    for r, (y0, y1) in enumerate(ROWS):
        for (x0, x1) in COLS[r]:
            im = sheet.crop((x0, y0, x1 + 1, y1 + 1))
            px = im.load()
            # le socle en bois occupe le bas : les traits d'impact sont dans le tiers supérieur
            for y in range(im.height // 3):
                for x in range(im.width):
                    if is_mark(*px[x, y]):
                        px[x, y] = (0, 0, 0, 0)
            a = im.split()[3].point(lambda v: 255 if v >= 128 else 0)
            im.putalpha(a)
            im = im.crop(im.getbbox())
            red = mc.reduce(im)
            reduced.append(red)
            bodies += [c for c in red[2].values() if c != "D"]
    pal_img = Image.new("RGB", (len(bodies), 1))
    pal_img.putdata([tuple(int(v) for v in c) for c in bodies])
    p = pal_img.quantize(colors=9, method=Image.Quantize.MEDIANCUT).getpalette()[:27]
    pal = [tuple(p[k:k + 3]) for k in range(0, 27, 3)]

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
        out.paste(s, (i * cw + (cw - s.width) // 2, ch - s.height))
    out.save("assets/gfx/bear_trap.png")
    print("planche", out.size, "case", cw, ch)
