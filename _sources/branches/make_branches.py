# _sources/branches/make_branches.py — Branches d'arbre au-dessus des allées (planche du développeur,
# 07/12/2026), converties en pixel art 16 bits : 2 branches, même échelle (×0,062).
# L'ombre douce de la planche (semi-transparente) est retirée ; le jeu dessine sa propre ombre au sol.
# Usage (depuis la racine du projet) : python3 _sources/branches/make_branches.py
# Sortie : assets/gfx/branches_jungle.png (2 cases côte à côte, posées en bas) ;
#          la taille des cases est affichée (à reporter dans data/tilesets/jungle.lua).
import sys
sys.path.insert(0, "_sources/items")
import make_chest as mc
from PIL import Image

SRC = "_sources/branches/branches_sheet.png"
BOXES = [(244, 105, 1884, 737), (73, 911, 1995, 2006)]
mc.SCALE = 0.062
mc.OUTLINE = (20, 14, 10, 255)
mc.DARK = (28, 20, 14)


def binarize(im):
    im.putalpha(im.split()[3].point(lambda v: 255 if v >= 140 else 0))
    return im


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    reduced, colors = [], []
    for box in BOXES:
        red = mc.reduce(binarize(sheet.crop(box)))
        reduced.append(red)
        colors += [c for c in red[2].values() if c != "D"]
    img = Image.new("RGB", (len(colors), 1))
    img.putdata([tuple(int(v) for v in c) for c in colors])
    n = 12
    p = img.quantize(colors=n, method=Image.Quantize.MEDIANCUT).getpalette()[:3 * n]
    pal = [tuple(p[k:k + 3]) for k in range(0, 3 * n, 3)]
    pal += [(96, 120, 44), (132, 150, 60), (186, 170, 70)]  # mousses et lichens (minoritaires)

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
    out.save("assets/gfx/branches_jungle.png")
    print("planche", out.size, "case", cw, ch, "branches", [s.size for s in sprites])
