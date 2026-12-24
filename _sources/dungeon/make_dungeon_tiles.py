# _sources/dungeon/make_dungeon_tiles.py — Planche de tuiles des donjons du Souterrain (17/12/2026),
# même disposition que la planche de la jungle (data/tilesets/jungle.lua) pour que le moteur la lise
# sans changement. Dessinée en Python dans la palette de pierre grise de la planche de décor du
# développeur. Les cases communes (torches, ombres, portes, sortie, entrée, gravats, fissure du mur
# secret) sont reprises de la planche de la jungle.
# Usage (depuis la racine du projet) : python3 _sources/dungeon/make_dungeon_tiles.py
# Sortie : assets/gfx/tiles_souterrain.png (256 × 112).
import random
from PIL import Image

JUNGLE = "assets/gfx/placeholder_jungle_tiles.png"
OUT = "assets/gfx/tiles_souterrain.png"
T = 16

# Palette (pierre grise un peu bleutée, mousse, terre)
SLAB = [(78, 78, 88), (92, 92, 102), (104, 104, 114), (118, 118, 126)]
MORTAR = (58, 58, 68)
WALL_TOP = [(50, 50, 62), (58, 58, 70), (66, 66, 78)]
WALL_SEAM = (38, 38, 48)
RIM = (100, 100, 116)
FACE = [(86, 84, 98), (100, 98, 112), (116, 114, 126)]
FACE_MORTAR = (50, 48, 60)
MOSS = [(70, 96, 54), (92, 120, 62)]
DIRT = [(86, 74, 62), (100, 86, 70)]
ENGRAVE = (64, 64, 74)


def floor_tile(rnd, kind):
    im = Image.new("RGBA", (T, T))
    p = im.load()
    for y in range(T):
        for x in range(T):
            c = SLAB[1] if rnd.random() < 0.6 else SLAB[rnd.choice((0, 2))]
            if kind == "dirt":
                c = DIRT[rnd.random() < 0.5]
            p[x, y] = c + (255,)
    if kind != "dirt":
        # dalles de 8 × 8 décalées d'une rangée à l'autre
        off = 0 if kind in ("plain", "moss") else 4
        for y in range(T):
            for x in range(T):
                if y % 8 == 7 or (x + (off if (y // 8) % 2 else 0)) % 8 == 7:
                    p[x, y] = MORTAR + (255,)
                elif y % 8 == 0 or (x + (off if (y // 8) % 2 else 0)) % 8 == 0:
                    p[x, y] = SLAB[3] + (255,)  # arête claire
    if kind == "crack":
        x, y = rnd.randrange(2, 13), rnd.randrange(2, 6)
        for _ in range(7):
            p[x, y] = MORTAR + (255,)
            x += rnd.choice((-1, 0, 1)); y += 1
            x = max(0, min(15, x))
    if kind == "moss":
        for _ in range(14):
            x, y = rnd.randrange(T), rnd.randrange(T)
            p[x, y] = MOSS[rnd.random() < 0.5] + (255,)
    if kind == "engraved":
        for i in range(3, 13):
            for (x, y) in ((i, 3), (i, 12), (3, i), (12, i)):
                p[x, y] = ENGRAVE + (255,)
        for i in range(6, 10):
            for (x, y) in ((i, 6), (i, 9), (6, i), (9, i)):
                p[x, y] = ENGRAVE + (255,)
    return im


def wall_tile(rnd, mask):
    n, e, s, w = mask & 1, mask & 2, mask & 4, mask & 8
    im = Image.new("RGBA", (T, T))
    p = im.load()
    for y in range(T):
        for x in range(T):
            c = WALL_TOP[1] if rnd.random() < 0.7 else WALL_TOP[rnd.choice((0, 2))]
            if (x + (4 if (y // 8) % 2 else 0)) % 8 == 0 or y % 8 == 0:
                c = WALL_SEAM
            p[x, y] = c + (255,)
    if not n:
        for x in range(T): p[x, 0] = RIM + (255,)
    if not w:
        for y in range(T): p[0, y] = RIM + (255,)
    if not e:
        for y in range(T): p[T - 1, y] = (52, 52, 64, 255)
    if not s:
        # face de briques visible (le sol est au sud)
        top = 8
        for y in range(top, T):
            for x in range(T):
                row = (y - top) // 4
                bx = (x + (4 if row % 2 else 0)) % 8
                if (y - top) % 4 == 3 or bx == 7:
                    c = FACE_MORTAR
                else:
                    c = FACE[1] if rnd.random() < 0.7 else FACE[rnd.choice((0, 2))]
                    if (y - top) % 4 == 0: c = FACE[2]
                p[x, y] = c + (255,)
        for x in range(T):
            p[x, top - 1] = RIM + (255,)
            p[x, T - 1] = (36, 34, 44, 255)
    return im


def overlay(rnd, kind):
    im = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    p = im.load()
    if kind == "pebbles":
        for _ in range(4):
            x, y = rnd.randrange(2, 13), rnd.randrange(4, 13)
            p[x, y] = SLAB[3] + (255,); p[x + 1, y] = SLAB[2] + (255,); p[x, y + 1] = MORTAR + (255,)
    elif kind == "crack":
        x, y = 4, 3
        for _ in range(10):
            p[x, y] = (46, 46, 56, 255)
            x += rnd.choice((0, 1)); y += 1
    elif kind == "puddle":
        for y in range(8, 13):
            for x in range(4, 13):
                if ((x - 8) / 4.5) ** 2 + ((y - 10.5) / 2.5) ** 2 < 1:
                    p[x, y] = (70, 96, 110, 170)
        p[6, 9] = (150, 180, 190, 200)
    elif kind == "moss":
        for _ in range(9):
            x, y = rnd.randrange(3, 13), rnd.randrange(5, 13)
            p[x, y] = MOSS[rnd.random() < 0.5] + (255,)
    elif kind == "bone":
        for x in range(5, 11):
            p[x, 9] = (214, 204, 176, 255)
        for (x, y) in ((4, 8), (4, 10), (11, 8), (11, 10)):
            p[x, y] = (226, 216, 190, 255)
    elif kind == "chain":  # chaîne qui pend du mur (sur la face)
        for y in range(8, 15):
            p[7, y] = (120, 120, 130, 255) if y % 2 else (80, 80, 92, 255)
            if y % 2 == 0: p[8, y] = (100, 100, 112, 255)
    elif kind == "drip":  # traînée d'humidité
        for y in range(8, 15):
            p[10, y] = (60, 76, 86, 200)
            if y > 11: p[11, y] = (60, 76, 86, 140)
    return im


def stairs():
    im = Image.new("RGBA", (T, T))
    p = im.load()
    for y in range(T):
        step = y // 4
        for x in range(T):
            v = 120 - step * 26 - (8 if y % 4 == 3 else 0)
            c = (max(14, v), max(14, v), max(18, v + 8))
            if x in (0, T - 1): c = (40, 40, 50)
            p[x, y] = c + (255,)
    return im


def entrance_slab(rnd):
    im = floor_tile(rnd, "plain")
    p = im.load()
    for i in range(T):
        for (x, y) in ((i, 0), (i, T - 1), (0, i), (T - 1, i)):
            p[x, y] = (140, 132, 110, 255)
    for (x, y) in ((7, 5), (8, 5), (6, 6), (9, 6), (5, 7), (10, 7), (7, 6), (8, 6), (7, 7), (8, 7), (7, 8), (8, 8), (7, 9), (8, 9)):
        p[x, y] = (170, 160, 130, 255)  # flèche gravée
    return im


def rock_mass(rnd, size=48):
    """Amas de roche sombre posé sur la masse des murs (remplace les arbres de la jungle)."""
    from PIL import ImageDraw
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for _ in range(7):
        cx, cy = rnd.randrange(10, size - 10), rnd.randrange(12, size - 8)
        r = rnd.randrange(7, 13)
        pts = []
        import math
        for k in range(7):
            a = k / 7 * 2 * math.pi + rnd.random() * 0.4
            rr = r * (0.75 + rnd.random() * 0.35)
            pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.85))
        d.polygon(pts, fill=(60, 60, 72, 255), outline=(26, 26, 34, 255))
        d.line([pts[4], pts[5], pts[6]], fill=(88, 88, 104, 255))  # arête éclairée en haut
    return im


def main():
    rnd = random.Random(1417)
    jungle = Image.open(JUNGLE).convert("RGBA")
    out = jungle.copy()

    def put(im, col, row):
        out.paste(Image.new("RGBA", (T, T), (0, 0, 0, 0)), (col * T, row * T))
        out.paste(im, (col * T, row * T))

    # rangée 0 : rien au-delà des 8 sols (restes de la planche de la jungle)
    out.paste(Image.new("RGBA", (T * 8, T), (0, 0, 0, 0)), (T * 8, 0))
    # sortie : escalier qui descend dans le noir ; entrée : dalle claire encadrée
    put(stairs(), 10, 2)
    put(entrance_slab(rnd), 11, 2)
    # porte ouverte : l'encadrement de pierre de la jungle, le sol de dalles au milieu (plus d'herbe)
    door = jungle.crop((9 * T, 2 * T, 10 * T, 3 * T))
    slab = floor_tile(rnd, "plain")
    dp, sp = door.load(), slab.load()
    for y in range(T):
        for x in range(T):
            r, g, b, a = dp[x, y]
            if a > 0 and g > r + 12 and g > b + 12:  # vert de l'herbe
                dp[x, y] = sp[x, y]
    put(door, 9, 2)
    # rangée 0 : 8 sols (1-3 dalles, 4-5 mousse / fissure, 6-7 dalle gravée, 8 terre)
    kinds = ["plain", "plain", "offset", "moss", "crack", "engraved", "engraved", "dirt"]
    for i, k in enumerate(kinds):
        put(floor_tile(rnd, k), i, 0)
    # rangée 1 : 16 murs selon le masque des voisins
    for m in range(16):
        put(wall_tile(rnd, m), m, 1)
    # rangée 2 : « lianes » → chaîne et traînée d'humidité ; murets de ruine → face de briques claires
    put(overlay(rnd, "chain"), 1, 2)
    put(overlay(rnd, "drip"), 2, 2)
    for col in (13, 14):
        face = wall_tile(rnd, 1 | 2 | 8)  # face seule (sud ouvert)
        clear = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        clear.paste(face.crop((0, 7, T, T)), (0, 7))
        put(clear, col, 2)
    # rangée 3 : petits décors du sol
    for i, k in enumerate(["pebbles", "crack", "puddle", "moss", "bone"]):
        put(overlay(rnd, k), i, 3)
    # rangées 4-6 : 2 amas de roche (48 × 48) à la place des arbres
    out.paste(Image.new("RGBA", (96, 48), (0, 0, 0, 0)), (0, 64))
    out.paste(rock_mass(rnd), (0, 64))
    out.paste(rock_mass(rnd), (48, 64))
    out.save(OUT)
    print("tuiles", out.size)


if __name__ == "__main__":
    main()
