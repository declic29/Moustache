# _sources/grass/make_grass.py — Éléments de jungle (planche « tileset_grass_platform » du développeur,
# 07/12/2026), convertis en pixel art 16 bits et adaptés à la vue de dessus 3/4 :
#   - parois de terre (3 blocs + variante à l'arête de poisson) → paroi des gouffres (×0,115 : 32 px de
#     haut, la hauteur de la bande de vide) ;
#   - touffes et buttes d'herbe → décor au sol ; herbes retombantes → accrochées en haut des murs ;
#   - souche moussue et racines épineuses → décor posé au pied des murs (×0,06).
# Les plateformes longues, la planche de bois, le bloc moussu et le bloc percé (pensés pour une vue
# de côté) ne sont pas utilisés.
# Usage (depuis la racine du projet) : python3 _sources/grass/make_grass.py
# Sorties : assets/gfx/chasm_dirt.png (4 cases de 32×32 : gauche, milieu, droite, milieu arête),
#           assets/gfx/decor_grass.png + data/decor_grass_layout.lua (rectangles nommés).
import sys
sys.path.insert(0, "_sources/items")
import make_chest as mc
from PIL import Image

SRC = "_sources/grass/grass_sheet.png"
DIRT = {"left": (37, 70, 319, 343), "middle": (373, 69, 658, 342), "right": (705, 71, 987, 344),
        "fish": (117, 419, 393, 681)}
DECOR = {
    "tuft_small": (717, 1296, 1033, 1494),
    "tuft_rock": (1017, 270, 1255, 480),
    "tuft_mid": (1056, 832, 1408, 997),
    "mound": (25, 1187, 645, 1505),
    "mound_big": (63, 1492, 1135, 2032),
    "hang_left": (1076, 474, 1445, 816),
    "hang_right": (1554, 792, 1908, 1138),
    "stump": (1271, 1097, 1910, 1580),
    "thorns": (1149, 1658, 2041, 2011),
}
GREENS = [(96, 120, 44), (132, 150, 60), (186, 176, 70), (226, 214, 96), (150, 200, 210),
          (92, 34, 26), (128, 52, 34), (176, 140, 110), (210, 170, 60)]  # verts, fleurs, racines épineuses


def binarize(im):
    im.putalpha(im.split()[3].point(lambda v: 255 if v >= 128 else 0))
    return im


def keep_main(im):
    """Retire les bouts d'images voisines pris dans le cadre : garde les zones d'au moins 15 % de la
    plus grande."""
    import numpy as np
    from scipy import ndimage
    a = np.array(im)
    lab, n = ndimage.label(a[:, :, 3] > 0, structure=np.ones((3, 3)))
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        big = sizes.max()
        keep = np.isin(lab, [i + 1 for i, sz in enumerate(sizes) if sz >= 0.15 * big])
        a[~keep] = 0
        im = Image.fromarray(a)
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def convert(sheet, boxes, scale, n_colors, extra, outline=True):
    mc.SCALE = scale
    reduced, colors = {}, []
    for name, box in boxes.items():
        red = mc.reduce(keep_main(binarize(sheet.crop(box))))
        reduced[name] = red
        colors += [c for c in red[2].values() if c != "D"]
    img = Image.new("RGB", (len(colors), 1))
    img.putdata([tuple(int(v) for v in c) for c in colors])
    p = img.quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT).getpalette()[:3 * n_colors]
    pal = [tuple(p[k:k + 3]) for k in range(0, 3 * n_colors, 3)] + extra

    def nearest(c):
        return min(pal, key=lambda q: sum((a - b) ** 2 for a, b in zip(c, q)))

    out = {}
    for name, (tw, th, cells) in reduced.items():
        im = Image.new("RGBA", (tw + 2, th + 2), (0, 0, 0, 0))
        op = im.load()
        for (x, y), c in cells.items():
            op[x + 1, y + 1] = ((26, 20, 14) if c == "D" else nearest(c)) + (255,)
        W, H = im.size
        solid = [[op[x, y][3] > 0 for x in range(W)] for y in range(H)]
        for y in range(H if outline else 0):
            for x in range(W):
                if not solid[y][x]:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < W and 0 <= ny < H and solid[ny][nx]:
                            op[x, y] = (22, 18, 12, 255)
                            break
        out[name] = im.crop(im.getbbox())
    return out


if __name__ == "__main__":
    sheet = Image.open(SRC).convert("RGBA")
    # Paroi des gouffres : 32 × 32, sans contour en haut ni en bas (elle se raccorde au sol et au vide)
    dirt = convert(sheet, DIRT, 0.118, 12, [(92, 80, 62), (130, 116, 92)], outline=False)
    atlas = Image.new("RGBA", (32 * 4, 32), (0, 0, 0, 0))
    for i, name in enumerate(["left", "middle", "right", "fish"]):
        im = dirt[name].resize((32, 32), Image.NEAREST)
        atlas.paste(im, (i * 32, 0))
    atlas.save("assets/gfx/chasm_dirt.png")
    # Décor
    deco = convert(sheet, DECOR, 0.06, 12, GREENS)
    x, rows, row_h, y = 0, [], 0, 0
    width = 256
    layout = {}
    placed = []
    for name in DECOR:
        im = deco[name]
        if x + im.width > width:
            x, y, row_h = 0, y + row_h + 1, 0
        layout[name] = (x, y, im.width, im.height)
        placed.append((name, x, y))
        x += im.width + 1
        row_h = max(row_h, im.height)
    sheet_out = Image.new("RGBA", (width, y + row_h), (0, 0, 0, 0))
    for name, px, py in placed:
        sheet_out.paste(deco[name], (px, py))
    sheet_out.save("assets/gfx/decor_grass.png")
    with open("data/decor_grass_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/decor_grass_layout.lua — généré par _sources/grass/make_grass.py (ne pas modifier à la main)\n")
        f.write("return {\n")
        for name, (lx, ly, lw, lh) in layout.items():
            f.write(f"  {name} = {{ x = {lx}, y = {ly}, w = {lw}, h = {lh} }},\n")
        f.write("}\n")
    print("décor", sheet_out.size, layout)
