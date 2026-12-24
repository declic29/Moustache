# _sources/dungeon/make_dungeon_props.py — Décor des donjons du Souterrain (planche « éléments de donjon
# en ruines » du développeur, 17/12/2026), converti en pixel art 16 bits à l'échelle du chat (×0,11 en
# général : un pilier fait environ 38 px de haut, le chat 34).
# Usage (depuis la racine du projet) : python3 _sources/dungeon/make_dungeon_props.py
# Sorties : assets/gfx/props_souterrain.png + data/props_souterrain_layout.lua (rectangles nommés).
# Le coffre de la planche n'est pas repris (les coffres du jeu ont leur propre animation). La toile
# d'araignée et la cage deviennent des taches noires à cette taille : la toile est redessinée en fils
# fins (cobweb, toile d'angle accrochée en haut à gauche, cobweb_r : en haut à droite), la cage n'est
# pas reprise.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
from PIL import Image
import make_grass as mg

SRC = "_sources/dungeon/dungeon_props_sheet.png"
S = 0.11
ITEMS = [  # nom, rectangle sur la planche, échelle
    ("pillar", (35, 10, 171, 355), S),
    ("pillar_carved", (201, 27, 328, 355), S),
    ("pillar_vines", (363, 11, 489, 354), S),
    ("pillar_broken", (518, 73, 640, 355), S),
    ("pillar_short", (660, 84, 797, 355), S),
    ("statue_hooded", (814, 14, 985, 371), S),
    ("totem", (1003, 19, 1211, 370), S),
    ("magic_circle", (1199, 82, 1507, 348), 0.09),
    ("rocks_big", (14, 366, 212, 544), S),
    ("rocks_mid", (224, 384, 407, 533), S),
    ("rocks_fallen", (392, 370, 535, 541), S),
    ("rocks_scatter", (591, 366, 786, 541), S),
    ("rocks_small", (800, 381, 927, 535), S),
    ("boulder", (933, 378, 1078, 543), S),
    ("rock_block", (1115, 380, 1236, 526), S),
    ("arch", (1251, 355, 1521, 562), S),
    ("block", (29, 551, 146, 668), S),
    ("slab_carved", (159, 548, 287, 682), S),
    ("urn", (486, 559, 580, 690), S),
    ("pot_broken", (587, 550, 712, 721), S),
    ("urn_small", (712, 552, 798, 683), S),
    ("skull", (1007, 562, 1083, 640), 0.12),
    ("skeleton", (1183, 559, 1387, 669), S),
    ("animal_skull", (1390, 582, 1514, 706), S),
    ("block_cracked", (23, 669, 150, 795), S),
    ("slab_plate", (164, 689, 292, 790), S),
    ("slab_square", (309, 686, 447, 811), S),
    ("bowl", (703, 689, 824, 794), S),
    ("ribcage", (1228, 699, 1393, 824), S),
    ("tomb", (17, 795, 349, 999), S),
    ("pillar_ruin", (370, 800, 584, 1006), S),
    ("runestone", (589, 769, 730, 1012), S),
    ("crystal", (727, 806, 835, 998), S),
    ("floor_slabs", (850, 826, 1027, 1006), S),
    ("rocks_moss", (1158, 834, 1312, 1008), S),
    ("lantern", (1328, 895, 1414, 1009), 0.13),
]
EXTRA = [(255, 214, 110), (150, 110, 255), (120, 230, 255)]  # flamme, cristal, runes lumineuses
SHEET_W = 256


def cobweb(size=22, mirror=False):
    """Toile d'angle : rayons depuis le coin et fils en arc, gris pâle translucide, sans contour."""
    import math
    from PIL import ImageDraw
    big = 4
    im = Image.new("RGBA", (size * big, size * big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    col = (214, 218, 228, 255)
    R = size * big
    angles = [math.radians(a) for a in (4, 33, 60, 86)]
    for a in angles:
        d.line([(0, 0), (math.cos(a) * R, math.sin(a) * R)], fill=col, width=big)
    for k in (0.35, 0.65, 0.95):
        pts = [(math.cos(a) * R * k * (0.92 + 0.08 * (i % 2)), math.sin(a) * R * k * (0.92 + 0.08 * (i % 2)))
               for i, a in enumerate(angles)]
        for p, q in zip(pts, pts[1:]):
            mid = ((p[0] + q[0]) / 2 * 0.9, (p[1] + q[1]) / 2 * 0.9)  # fil qui pend un peu
            d.line([p, mid, q], fill=col, width=big)
    im = im.resize((size, size), Image.BOX)
    px = im.load()
    for y in range(size):
        for x in range(size):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 0 if a < 90 else min(170, a))
    return im.transpose(Image.FLIP_LEFT_RIGHT) if mirror else im


def main():
    sheet = Image.open(SRC).convert("RGBA")
    imgs = []
    for name, box, scale in ITEMS:
        im = mg.convert(sheet, {name: box}, scale, 12, EXTRA)[name]
        imgs.append((name, im))
    imgs.append(("cobweb", cobweb()))
    imgs.append(("cobweb_r", cobweb(mirror=True)))
    # rangement en lignes
    x = y = row_h = 0
    rects = {}
    for name, im in imgs:
        if x + im.width > SHEET_W:
            x, y, row_h = 0, y + row_h + 1, 0
        rects[name] = (x, y, im.width, im.height)
        x += im.width + 1
        row_h = max(row_h, im.height)
    out = Image.new("RGBA", (SHEET_W, y + row_h), (0, 0, 0, 0))
    for name, im in imgs:
        r = rects[name]
        out.alpha_composite(im, (r[0], r[1]))
    out.save("assets/gfx/props_souterrain.png")
    with open("data/props_souterrain_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/props_souterrain_layout.lua — généré par _sources/dungeon/make_dungeon_props.py : ne pas\n")
        f.write("-- modifier à la main. Pour chaque objet : rectangle dans assets/gfx/props_souterrain.png (x, y, w, h).\n")
        f.write("return {\n")
        for name, _ in imgs:
            r = rects[name]
            f.write("  %s = { x = %d, y = %d, w = %d, h = %d },\n" % (name, r[0], r[1], r[2], r[3]))
        f.write("}\n")
    print("décors", len(imgs), "planche", out.size)
    for name, im in imgs:
        print(" ", name, im.size)


if __name__ == "__main__":
    main()
