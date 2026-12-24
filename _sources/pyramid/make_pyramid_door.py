# _sources/pyramid/make_pyramid_door.py — Grande porte à patte de chat de la pyramide et petite pyramide
# dorée de la carte (dessinées par Claude le 23/12/2026, couleurs des planches du développeur : grès,
# or, bleu lapis).
# Usage (depuis la racine du projet) : python3 _sources/pyramid/make_pyramid_door.py
# Sorties : assets/gfx/pyramid_door.png (48 × 44, 2 images : fermée, ouverte) et
#           assets/gfx/map_pyramid.png (32 × 26).
from PIL import Image, ImageDraw

OUT = "#2c1c0c"
SAND, SAND_D, SAND_L = "#c8904a", "#9a6630", "#e6b672"
GOLD, GOLD_D, GOLD_L = "#e8b43a", "#a8741c", "#ffe08a"
BLUE, BLUE_D = "#2c4c9c", "#1a2e64"


def paw(d, cx, cy, col, dark):
    d.ellipse([cx - 5, cy - 1, cx + 5, cy + 7], fill=col, outline=dark)          # coussinet
    for ox, oy in ((-6, -5), (-2, -8), (2, -8), (6, -5)):                          # doigts
        d.ellipse([cx + ox - 2, cy + oy - 2, cx + ox + 2, cy + oy + 2], fill=col, outline=dark)


def door(open_):
    im = Image.new("RGBA", (48, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 4, 47, 43], fill=SAND, outline=OUT)                           # encadrement de grès
    d.rectangle([0, 0, 47, 7], fill=SAND_L, outline=OUT)                           # linteau
    for x in range(2, 46, 4):                                                     # frise bleu et or
        d.rectangle([x, 2, x + 1, 5], fill=BLUE if (x // 4) % 2 else GOLD)
    d.rectangle([5, 10, 42, 43], fill=OUT)
    if open_:
        d.rectangle([6, 11, 41, 43], fill="#0c0806")                               # passage sombre
        d.rectangle([6, 11, 9, 43], fill=GOLD_D)                                   # battants ouverts
        d.rectangle([38, 11, 41, 43], fill=GOLD_D)
    else:
        d.rectangle([6, 11, 23, 43], fill=GOLD, outline=GOLD_D)                    # deux battants dorés
        d.rectangle([24, 11, 41, 43], fill=GOLD, outline=GOLD_D)
        d.line([24, 11, 24, 43], fill=OUT)
        d.line([7, 12, 22, 12], fill=GOLD_L)
        d.line([25, 12, 40, 12], fill=GOLD_L)
        d.ellipse([12, 17, 35, 40], fill=BLUE, outline=BLUE_D)                     # médaillon lapis
        paw(d, 24, 30, GOLD_L, GOLD_D)                                             # patte de chat
    return im


def map_pyramid():
    im = Image.new("RGBA", (32, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(16, 1), (31, 24), (1, 24)], fill=GOLD, outline=OUT)
    d.polygon([(16, 1), (31, 24), (16, 24)], fill=GOLD_D)                          # face à l'ombre
    for y in range(6, 24, 4):                                                     # assises de pierre
        half = (y - 1) * 15 // 23
        d.line([16 - half + 1, y, 16 + half - 1, y], fill=GOLD_D if y % 8 else GOLD_L)
    d.rectangle([13, 17, 18, 24], fill="#3a2410", outline=OUT)                    # porte
    d.point((16, 2), fill=GOLD_L)
    return im


if __name__ == "__main__":
    strip = Image.new("RGBA", (96, 44), (0, 0, 0, 0))
    strip.alpha_composite(door(False), (0, 0))
    strip.alpha_composite(door(True), (48, 0))
    strip.save("assets/gfx/pyramid_door.png")
    map_pyramid().save("assets/gfx/map_pyramid.png")
    print("porte et pyramide de carte")
