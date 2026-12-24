# _sources/egypte/make_egypt_tiles.py — Planche de tuiles des temples d'Égypte (21/12/2026), même
# disposition que la jungle et le Souterrain (data/tilesets/jungle.lua) pour que le moteur la lise sans
# changement. Reprend le dessin des donjons (_sources/dungeon/make_dungeon_tiles.py) dans la palette de
# grès doré des planches du développeur :
#   - sols : les dalles de grès de la 2e planche (egypt_atlas_sheet.png), réduites à 16 × 16 ;
#   - murs : blocs de grès, la face visible porte la frise bleue et or des murs des planches ;
#   - amas posés sur la masse des murs : blocs de grès écroulés (à la place des rochers sombres).
# Usage (depuis la racine du projet) : python3 _sources/egypte/make_egypt_tiles.py
# Sortie : assets/gfx/tiles_egypte.png (256 × 112).
import math
import random
import sys
sys.path.insert(0, "_sources/dungeon")
from PIL import Image, ImageDraw
import make_dungeon_tiles as md

OUT = "assets/gfx/tiles_egypte.png"
SHEET = "_sources/egypte/egypt_atlas_sheet.png"
T = 16
# dalles de grès unies et fendillées de la 2e planche (rectangles)
FLOOR_BOXES = [(12, 354, 149, 483), (153, 353, 288, 483), (292, 354, 424, 483)]

# Palette du grès (claire → sombre), de la frise et du sable
md.SLAB = [(196, 138, 70), (214, 156, 82), (228, 172, 96), (240, 192, 118)]
md.MORTAR = (150, 96, 44)
md.WALL_TOP = [(92, 58, 30), (100, 64, 34), (108, 70, 38)]  # sombre : murs bien distincts du sol
md.WALL_SEAM = (80, 50, 26)
md.RIM = (178, 124, 66)
md.FACE = [(190, 130, 64), (206, 146, 76), (222, 164, 90)]
md.FACE_MORTAR = (136, 86, 40)
md.MOSS = [(222, 186, 120), (236, 204, 140)]   # « mousse » : traînées de sable
md.DIRT = [(214, 174, 112), (226, 188, 124)]   # sable
md.ENGRAVE = (160, 104, 50)
BLUE, BLUE_D, GOLD = (44, 76, 150), (28, 44, 96), (236, 186, 70)


def sheet_floor(sheet, box):
    """Dalle de grès de la planche, réduite à 16 × 16 (sans le contour sombre arrondi)."""
    x0, y0, x1, y1 = box
    inset = 6
    im = sheet.crop((x0 + inset, y0 + inset, x1 - inset, y1 - inset)).convert("RGB")
    im = im.resize((T, T), Image.BOX)
    pal = Image.new("P", (1, 1))
    pal.putpalette(sum([list(c) for c in md.SLAB + [md.MORTAR, md.ENGRAVE, (178, 120, 58)]], []) + [0] * (3 * 249))
    im = im.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGBA")
    # joints nets des 4 dalles (comme les dalles dessinées), les fissures de la planche restent
    px = im.load()
    for i in range(T):
        for (x, y) in ((i, 7), (i, 15), (7, i), (15, i)):
            px[x, y] = md.MORTAR + (255,)
        for (x, y) in ((i, 0), (i, 8), (0, i), (8, i)):
            if px[x, y][:3] != md.MORTAR:
                px[x, y] = md.SLAB[3] + (255,)
    return im


def to_sandstone(im):
    """Pierre grise (cases reprises de la jungle et du donjon) → teintes de grès, transparence gardée."""
    px = im.load()
    dark, light = (64, 40, 18), (244, 204, 142)
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and abs(r - g) < 16 and abs(g - b) < 18:
                t = (r + g + b) / 765
                px[x, y] = tuple(int(dark[k] + (light[k] - dark[k]) * t) for k in range(3)) + (a,)
    return im


def egypt_wall(rnd, mask):
    """Mur de grès ; sur la face visible (sud ouvert), frise bleue et or sous l'arête."""
    im = md.wall_tile(rnd, mask)
    p = im.load()
    for y in range(T):  # arêtes sombres bleutées du dessin du donjon → brun
        for x in range(T):
            c = p[x, y][:3]
            if c == (52, 52, 64): p[x, y] = (76, 46, 22, 255)
            elif c == (36, 34, 44): p[x, y] = (84, 52, 24, 255)
    if not mask & 4:
        for x in range(T):
            p[x, 8] = GOLD + (255,)
            p[x, 9] = (BLUE if (x // 2) % 2 == 0 else BLUE_D) + (255,)
            p[x, 10] = (BLUE if x % 4 else GOLD) + (255,)
            p[x, 11] = GOLD + (255,)
    return im


def sand_blocks(rnd, size=48):
    """Blocs de grès écroulés, posés sur la masse des murs."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for _ in range(4):
        w, h = rnd.randrange(10, 18), rnd.randrange(8, 13)
        x, y = rnd.randrange(2, size - w - 2), rnd.randrange(6, size - h - 2)
        d.rectangle([x, y, x + w, y + h], fill=(122, 80, 42, 255), outline=(66, 40, 18, 255))
        d.line([(x + 1, y + 1), (x + w - 1, y + 1)], fill=(156, 106, 56, 255))  # arête éclairée
        d.line([(x + 1, y + h - 1), (x + w - 1, y + h - 1)], fill=(98, 62, 30, 255))
    return im


def main():
    rnd = random.Random(2112)
    sheet = Image.open(SHEET).convert("RGBA")
    out = Image.open(md.JUNGLE).convert("RGBA").copy()

    def put(im, col, row):
        out.paste(Image.new("RGBA", (T, T), (0, 0, 0, 0)), (col * T, row * T))
        out.paste(im, (col * T, row * T))

    out.paste(Image.new("RGBA", (T * 8, T), (0, 0, 0, 0)), (T * 8, 0))
    put(md.stairs(), 10, 2)
    put(md.entrance_slab(rnd), 11, 2)
    door = out.crop((9 * T, 2 * T, 10 * T, 3 * T))
    slab = sheet_floor(sheet, FLOOR_BOXES[0])
    dp, sp = door.load(), slab.load()
    for y in range(T):
        for x in range(T):
            r, g, b, a = dp[x, y]
            if a > 0 and g > r + 12 and g > b + 12:  # vert de l'herbe → dalle
                dp[x, y] = sp[x, y]
    put(door, 9, 2)
    # rangée 0 : 1-3 dalles de la planche, 4 sable sur dalle, 5 fissure, 6-7 dalle gravée, 8 sable
    floors = [sheet_floor(sheet, b) for b in FLOOR_BOXES]
    put(floors[0], 0, 0)
    put(floors[1], 1, 0)
    put(floors[2], 2, 0)
    put(md.floor_tile(rnd, "moss"), 3, 0)
    put(md.floor_tile(rnd, "crack"), 4, 0)
    put(md.floor_tile(rnd, "engraved"), 5, 0)
    put(floors[0].transpose(Image.FLIP_LEFT_RIGHT), 6, 0)
    put(md.floor_tile(rnd, "dirt"), 7, 0)
    for m in range(16):
        put(egypt_wall(rnd, m), m, 1)
    put(md.overlay(rnd, "chain"), 1, 2)
    put(md.overlay(rnd, "drip"), 2, 2)
    for col in (13, 14):
        face = egypt_wall(rnd, 1 | 2 | 8)
        clear = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        clear.paste(face.crop((0, 7, T, T)), (0, 7))
        put(clear, col, 2)
    for i, k in enumerate(["pebbles", "crack", "moss", "moss", "bone"]):
        put(md.overlay(rnd, k), i, 3)
    # cases de pierre grise de la rangée 2 (fissure, chaîne, torche, ombres, porte, escalier, gravats) et
    # petits décors du sol : en grès
    for col in list(range(0, 13)):
        put(to_sandstone(out.crop((col * T, 2 * T, (col + 1) * T, 3 * T))), col, 2)
    for col in range(5):
        put(to_sandstone(out.crop((col * T, 3 * T, (col + 1) * T, 4 * T))), col, 3)
    out.paste(Image.new("RGBA", (96, 48), (0, 0, 0, 0)), (0, 64))
    out.paste(sand_blocks(rnd), (0, 64))
    out.paste(sand_blocks(rnd), (48, 64))
    out.save(OUT)
    print("tuiles", out.size)


if __name__ == "__main__":
    main()
