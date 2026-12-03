# _sources/traps/make_trap_tiles.py — Piège à pics et dalle de pression en pixel art 16 bits.
# Les illustrations du développeur (057-…, 058-…) sont en perspective isométrique : une réduction
# automatique les rend illisibles dans une case carrée de 16 px. Ces tuiles sont donc redessinées
# à la main (par code) en vue de dessus 3/4, en reprenant leurs couleurs et leurs détails :
# pierre cuivrée en blocs, rivets, pics coniques, dalle dorée gravée d'un losange et de flèches.
# Usage (depuis la racine du projet) : python3 _sources/traps/make_trap_tiles.py
# Sortie : assets/gfx/traps_jungle.png — 4 images de 16×24 px (la case occupe les 16 px du bas) :
#   1 pics levés, 2 pics à moitié, 3 pics rentrés, 4 dalle relevée, 5 dalle enfoncée
from PIL import Image

W, H = 16, 24          # image ; la case de sol = rangées 8 à 23
TOP = H - 16

C = {
    "o": (74, 40, 26),      # contour
    "d": (112, 66, 46),     # pierre ombre / joints
    "m": (166, 110, 80),    # pierre
    "l": (206, 150, 112),   # pierre claire
    "h": (232, 190, 152),   # reflet
    "r": (90, 62, 50),      # rivet sombre
    "R": (220, 200, 180),   # rivet reflet
    "k": (40, 22, 16),      # trou
    "s": (150, 92, 64),     # pic ombre
    "S": (196, 132, 92),    # pic
    "T": (240, 196, 150),   # pic reflet
    "g": (214, 146, 62),    # dalle dorée
    "G": (246, 196, 110),   # dalle claire
    "e": (156, 96, 40),     # gravure / bord dalle
}


def blank():
    return [[None] * W for _ in range(H)]


def put(img, x, y, c):
    if 0 <= x < W and 0 <= y < H:
        img[y][x] = c


def slab(img):
    """Dalle de pierre en blocs : bord éclairé en haut, face sombre en bas (vue 3/4)."""
    for y in range(TOP, H):
        for x in range(W):
            put(img, x, y, "m")
    for x in range(W):
        put(img, x, TOP, "o"); put(img, x, H - 1, "o")
        put(img, x, TOP + 1, "h")
        put(img, x, H - 2, "d"); put(img, x, H - 3, "d")   # face avant
    for y in range(TOP, H):
        put(img, 0, y, "o"); put(img, W - 1, y, "o")
    for y in range(TOP + 1, H - 3):
        put(img, 1, y, "l"); put(img, W - 2, y, "d")
    # joints des blocs du pourtour
    for x in (5, 10):
        put(img, x, TOP + 1, "d"); put(img, x, H - 2, "o"); put(img, x, H - 3, "o")
    for y in (TOP + 6, TOP + 11):
        put(img, 1, y, "d"); put(img, W - 2, y, "o")
    # rivets aux coins
    for (x, y) in ((2, TOP + 2), (W - 4, TOP + 2), (2, H - 6), (W - 4, H - 6)):
        put(img, x, y, "R"); put(img, x + 1, y, "r"); put(img, x, y + 1, "r"); put(img, x + 1, y + 1, "r")


# Pics : 5 en quinconce (3 derrière, 2 devant) ; centre des trous (le pic sort pointe en premier).
# Les 9 pics de l'illustration ne tiennent pas lisiblement dans 16 px.
HOLES = [(4, TOP + 6), (8, TOP + 6), (12, TOP + 6), (6, TOP + 11), (10, TOP + 11)]

# Cône vu de 3/4, de la pointe vers la base ; « T » côté éclairé (gauche), « s » côté ombre
CONE = [
    "..o..",
    ".oTo.",
    ".oTo.",
    ".oTso",
    "oTSso",
    "oTSso",
    "oTSso",
    "oTSso",
]


def holes(img):
    for (x, y) in HOLES:
        put(img, x - 1, y, "k"); put(img, x, y, "k"); put(img, x + 1, y, "k")
        put(img, x - 1, y + 1, "d"); put(img, x, y + 1, "d"); put(img, x + 1, y + 1, "d")


def spike(img, x, y, height):
    """Pic sorti de « height » rangées (pointe d'abord), base posée sur le trou (x, y)."""
    rows = CONE[:height]
    for k, row in enumerate(rows):
        yy = y - (len(rows) - 1 - k)
        for i, ch in enumerate(row):
            if ch != ".":
                put(img, x - 2 + i, yy, ch)


def spikes(img, height):
    slab(img)
    holes(img)
    if height > 0:
        for (x, y) in HOLES:  # de l'arrière vers l'avant
            spike(img, x, y, height)


def plate(img, pressed):
    slab(img)
    off = 1 if pressed else 0
    x0, y0, x1, y1 = 3, TOP + 3 + off, W - 4, H - 5 + off
    for y in range(y0 - 1, y1 + 2):
        for x in range(x0 - 1, x1 + 2):
            put(img, x, y, "o")
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(img, x, y, "e" if pressed else "g")
    if not pressed:
        for x in range(x0, x1 + 1):
            put(img, x, y0, "G")
        for y in range(y0, y1 + 1):
            put(img, x0, y, "G")
        for x in range(x0, x1 + 1):
            put(img, x, y1, "e")
    # gravure : petit losange au centre + 4 flèches
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    eng = "d" if pressed else "e"
    for (dx, dy) in ((0, -2), (1, -1), (2, 0), (1, 1), (0, 2), (-1, 1), (-2, 0), (-1, -1)):
        put(img, cx + dx, cy + dy, eng)
    for (x, y) in ((cx, y0 + 1), (cx, y1 - 1), (x0 + 1, cy), (x1 - 1, cy)):
        put(img, x, y, eng)
    if pressed:  # ombre du rebord sur la dalle enfoncée
        for x in range(x0, x1 + 1):
            put(img, x, y0, "o" if x % 2 else "d")


def to_image(img):
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = out.load()
    for y in range(H):
        for x in range(W):
            if img[y][x]:
                p[x, y] = C[img[y][x]] + (255,)
    return out


if __name__ == "__main__":
    frames = []
    for h in (8, 3, 0):  # levés, à moitié, rentrés
        img = blank(); spikes(img, h); frames.append(to_image(img))
    for pressed in (False, True):
        img = blank(); plate(img, pressed); frames.append(to_image(img))
    sheet = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * W, 0))
    sheet.save("assets/gfx/traps_jungle.png")
    print("assets/gfx/traps_jungle.png", sheet.size)
