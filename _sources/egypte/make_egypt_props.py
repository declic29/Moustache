# _sources/egypte/make_egypt_props.py — Décor des temples d'Égypte (21/12/2026), d'après les deux planches
# du développeur : egypt_props_sheet.png (« Feuille d'assets égyptiens de pyramide ») et
# egypt_atlas_sheet.png (« Atlas de jeu égyptien antique »). Converties en pixel art 16 bits à l'échelle
# du chat (×0,11 : une colonne fait environ 37 px de haut, le chat 34), comme le Souterrain.
# Usage (depuis la racine du projet) : python3 _sources/egypte/make_egypt_props.py
# Sorties : assets/gfx/props_egypte.png + data/props_egypte_layout.lua (rectangles nommés).
#
# Repris : panneaux de mur (fresque d'Anubis, niches à statue, torche murale, bas-relief au scarabée),
# colonnes et piliers, statues (pharaon, sphinx, Anubis), sarcophage, braseros, torches (flamme orange
# et bleue), vases et jarres, ruines et éboulis, caisse, tonneau, bannière, papyrus, dalles gravées
# (scarabée, œil d'Horus, pyramides, losange) posées à plat comme une dalle de 16 px.
# Pas repris (le jeu a déjà les siens, ou ils tromperaient le joueur) : coffres (animation du jeu), tas
# d'or (on le croirait ramassable), escaliers (ressemblent à la sortie), portail et porte (on les
# croirait ouverts ou ouvrables), fosse à pics et dalle à œil (ressemblent à des pièges). La toile
# d'araignée disparaît à cette taille : elle est redessinée en fils fins (comme au Souterrain).
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
sys.path.insert(0, "_sources/dungeon")
from PIL import Image
import make_grass as mg
import make_dungeon_props as mdp

SHEET_A = "_sources/egypte/egypt_props_sheet.png"   # 1re planche
SHEET_B = "_sources/egypte/egypt_atlas_sheet.png"   # 2e planche (atlas)
S = 0.11
W = 0.085  # panneaux de mur : pas plus hauts qu'une colonne
ITEMS = [  # nom, planche, rectangle, échelle
    # panneaux posés contre le mur du haut
    ("wall_anubis_fresco", SHEET_A, (526, 18, 716, 332), W),
    ("wall_niche_seated", SHEET_B, (814, 25, 1098, 337), W),
    ("wall_niche_standing", SHEET_B, (618, 15, 802, 339), W),
    ("wall_torch", SHEET_B, (1110, 27, 1329, 334), W),
    ("wall_scarab", SHEET_A, (1309, 786, 1526, 1010), W),
    ("banner", SHEET_B, (866, 771, 1015, 991), S),
    ("papyrus", SHEET_B, (1024, 778, 1151, 1001), S),
    # au pied des murs
    ("column", SHEET_B, (1356, 9, 1499, 347), S),
    ("column_lotus", SHEET_A, (1351, 8, 1487, 349), S),
    ("pillar", SHEET_B, (1020, 522, 1138, 765), S),
    ("pillar_broken", SHEET_B, (1140, 523, 1300, 771), S),
    ("ruins", SHEET_A, (987, 575, 1173, 773), S),
    ("rubble", SHEET_B, (969, 388, 1072, 505), S),
    ("rubble_small", SHEET_A, (997, 399, 1088, 517), S),
    ("sarcophagus", SHEET_B, (7, 552, 339, 767), S),
    ("statue_pharaoh", SHEET_B, (346, 488, 479, 769), S),
    ("statue_sphinx", SHEET_A, (357, 528, 505, 784), S),
    ("statue_anubis", SHEET_B, (499, 500, 633, 776), S),
    ("brazier", SHEET_B, (657, 511, 779, 764), S),
    ("brazier_small", SHEET_A, (888, 799, 987, 995), S),
    ("torch", SHEET_B, (696, 794, 767, 995), S),
    ("torch_blue", SHEET_B, (788, 792, 860, 983), S),
    ("vase_gold", SHEET_B, (1325, 355, 1395, 503), S),
    ("vase_blue", SHEET_B, (1399, 363, 1468, 504), S),
    ("vase_red", SHEET_B, (1470, 387, 1527, 504), S),
    ("jar_tall", SHEET_B, (795, 556, 894, 752), S),
    ("jar_round", SHEET_B, (898, 569, 993, 754), S),
    ("crate", SHEET_B, (8, 790, 161, 943), S),
    ("barrel", SHEET_B, (185, 784, 306, 958), S),
]
# dalles gravées : ramenées à une case de 16 × 16, posées à plat sur le sol
SLABS = [
    ("slab_scarab", SHEET_B, (429, 356, 560, 484)),
    ("slab_eye", SHEET_B, (567, 356, 704, 485)),
    ("slab_pyramids", SHEET_B, (710, 356, 828, 484)),
    ("slab_diamond", SHEET_B, (834, 357, 966, 484)),
]
EXTRA = [(255, 214, 110), (255, 150, 40), (120, 200, 255), (40, 80, 170), (236, 190, 70)]  # flammes, bleu, or
SHEET_W = 256


def main():
    sheets = {p: Image.open(p).convert("RGBA") for p in (SHEET_A, SHEET_B)}
    imgs = []
    for name, src, box, scale in ITEMS:
        im = mg.convert(sheets[src], {name: box}, scale, 14, EXTRA)[name]
        imgs.append((name, im))
    for name, src, box in SLABS:
        # sans contour : la dalle se fond dans le sol ; 16 × 16 pile
        im = mg.convert(sheets[src], {name: box}, 16.0 / (box[2] - box[0]), 12, EXTRA, outline=False)[name]
        imgs.append((name, im.resize((16, 16), Image.NEAREST)))
    imgs.append(("cobweb", mdp.cobweb()))
    imgs.append(("cobweb_r", mdp.cobweb(mirror=True)))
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
    out.save("assets/gfx/props_egypte.png")
    with open("data/props_egypte_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/props_egypte_layout.lua — généré par _sources/egypte/make_egypt_props.py : ne pas\n")
        f.write("-- modifier à la main. Pour chaque objet : rectangle dans assets/gfx/props_egypte.png (x, y, w, h).\n")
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
