# _sources/worldmap/make_map_icons.py — Icônes provisoires de la carte du monde (dessinées par code).
# Cases de 24×24 px : 1 temple à découvrir, 2 temple réussi (sommet doré + fanion), 3 temple caché
# (pierre violette, lueur), 4 panneau « monde suivant ».
# Usage (depuis la racine du projet) : python3 _sources/worldmap/make_map_icons.py
# Sortie : assets/gfx/map_icons.png
from PIL import Image

C = 24
OUT = (28, 22, 18, 255)


def put(px, x, y, c):
    if 0 <= x < C * 4 and 0 <= y < C:
        px[x, y] = c


def temple(px, ox, stone, light, dark, top=None, door=(20, 16, 14, 255)):
    # pyramide à 4 gradins, vue 3/4
    steps = [(2, 21, 20, 23), (4, 19, 18, 20), (6, 17, 16, 17), (8, 15, 14, 14)]
    for (x0, y1, x1, y0) in [(2, 22, 21, 19), (4, 18, 19, 15), (6, 14, 17, 11), (8, 10, 15, 7)]:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                c = light if y == y0 else (dark if x == x1 or y == y1 else stone)
                put(px, ox + x, y, c)
    # sanctuaire au sommet
    for y in range(3, 7):
        for x in range(9, 15):
            put(px, ox + x, y, top or stone)
    for x in range(9, 15):
        put(px, ox + x, 3, light if not top else top)
    # porte sombre
    for y in range(17, 23):
        for x in range(10, 14):
            put(px, ox + x, y, door)
    # contour
    W = C
    solid = [[px[ox + x, y][3] > 0 for x in range(W)] for y in range(C)]
    for y in range(C):
        for x in range(W):
            if not solid[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < C and solid[ny][nx]:
                        px[ox + x, y] = OUT
                        break


def sign(px, ox):
    wood, wl, wd = (140, 92, 50, 255), (176, 122, 70, 255), (96, 60, 32, 255)
    for y in range(8, 23):
        for x in range(11, 13):
            put(px, ox + x, y, wd if x == 12 else wood)
    for y in range(4, 11):
        for x in range(3, 21):
            put(px, ox + x, y, wl if y == 4 else (wd if y == 10 else wood))
    for x in range(17, 23):  # pointe de flèche
        h = 22 - x
        for y in range(7 - h // 2, 8 + h // 2):
            put(px, ox + x, y, wood)
    for x in range(6, 16, 3):  # inscription
        put(px, ox + x, 7, (60, 36, 20, 255))
    solid = [[px[ox + x, y][3] > 0 for x in range(C)] for y in range(C)]
    for y in range(C):
        for x in range(C):
            if not solid[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < C and 0 <= ny < C and solid[ny][nx]:
                        px[ox + x, y] = OUT
                        break


if __name__ == "__main__":
    im = Image.new("RGBA", (C * 4, C), (0, 0, 0, 0))
    px = im.load()
    temple(px, 0, (128, 120, 96, 255), (170, 162, 128, 255), (88, 82, 66, 255))
    temple(px, C, (128, 120, 96, 255), (170, 162, 128, 255), (88, 82, 66, 255), top=(236, 188, 64, 255))
    # fanion rouge sur le temple réussi
    for y in range(0, 4):
        put(px, C + 15, y, (70, 50, 30, 255))
    for (x, y) in ((16, 0), (17, 0), (18, 0), (16, 1), (17, 1), (16, 2)):
        put(px, C + x, y, (210, 50, 40, 255))
    temple(px, 2 * C, (112, 84, 140, 255), (168, 132, 200, 255), (70, 50, 96, 255),
           top=(150, 230, 220, 255), door=(40, 20, 60, 255))
    sign(px, 3 * C)
    im.save("assets/gfx/map_icons.png")
    print("icônes", im.size)
