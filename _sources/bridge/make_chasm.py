# _sources/bridge/make_chasm.py — Tuiles de gouffre de la jungle (dessinées par code, 16×16 px).
# Vue 3/4 : la rangée du haut montre la paroi rocheuse du bord opposé qui plonge dans le noir,
# la rangée du bas le vide, avec le rebord de terre du côté du joueur.
# Usage (depuis la racine du projet) : python3 _sources/bridge/make_chasm.py
# Sortie : assets/gfx/chasm_jungle.png (4 cases : paroi A, paroi B, vide A, vide B).
import random
from PIL import Image

T = 16
GRASS = [(46, 92, 34), (62, 118, 40), (34, 70, 28)]
ROCK = [(104, 88, 70), (88, 74, 60), (72, 60, 50), (120, 104, 84)]
ROOT = (66, 44, 26)
VOID = (8, 8, 10)
LIP = [(58, 40, 24), (40, 28, 18)]


def fade(c, k):
    return tuple(int(v * k + VOID[i] * (1 - k)) for i, v in enumerate(c))


def wall(seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (T, T), VOID + (255,))
    px = im.load()
    for y in range(T):
        for x in range(T):
            if y <= 1:
                c = GRASS[(x * 3 + y + seed) % 3]
            elif y == 2:
                c = GRASS[2] if rnd.random() < 0.55 else (30, 24, 18)   # herbe qui retombe
            else:
                strata = ROCK[((y // 3) + seed) % 4]
                if rnd.random() < 0.18:
                    strata = ROCK[rnd.randrange(4)]
                if y % 3 == 0 and rnd.random() < 0.7:
                    strata = (52, 42, 34)                                 # joints entre les strates
                k = max(0.0, 1.0 - (y - 3) / 10.0)                        # la paroi plonge dans le noir
                c = fade(strata, k)
            px[x, y] = c + (255,)
    # racines qui pendent
    for _ in range(2):
        x = rnd.randrange(1, T - 1)
        for y in range(2, 3 + rnd.randrange(4, 9)):
            px[x, y] = fade(ROOT, max(0.2, 1.0 - (y - 2) / 9.0)) + (255,)
    return im


def void(seed):
    rnd = random.Random(seed + 50)
    im = Image.new("RGBA", (T, T), VOID + (255,))
    px = im.load()
    for _ in range(3):                                                    # brume très sombre
        px[rnd.randrange(T), rnd.randrange(2, 12)] = (18, 20, 24, 255)
    for x in range(T):                                                    # rebord côté joueur
        px[x, 13] = (20, 16, 12, 255)
        px[x, 14] = LIP[0] + (255,)
        px[x, 15] = LIP[1] + (255,) if (x + seed) % 4 else (30, 60, 26, 255)
    return im


if __name__ == "__main__":
    out = Image.new("RGBA", (T * 4, T), (0, 0, 0, 0))
    for i, im in enumerate([wall(1), wall(2), void(1), void(2)]):
        out.paste(im, (i * T, 0))
    out.save("assets/gfx/chasm_jungle.png")
    print("planche", out.size)
