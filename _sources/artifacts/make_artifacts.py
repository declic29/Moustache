# _sources/artifacts/make_artifacts.py — Artefacts (pixel art du développeur).
# Usage (depuis la racine du projet) : python3 _sources/artifacts/make_artifacts.py
# Pour chaque artefact : assets/gfx/artifact_<nom>.png, affiché à sa taille d'origine dans la salle
# du trésor. Une réduction (fonction reduce) a été essayée : la statue de l'ange n'était plus
# reconnaissable à 40 px de haut ; elle est gardée pour d'éventuels artefacts plus simples.
from PIL import Image

ARTIFACTS = [("statue_of_angel", "angel", 40)]   # fichier source, nom, hauteur au sol (px)
# Chaussettes en or massif (planche du développeur, 07/12/2026) : 20 vues, on garde la 2e de la
# 1re rangée (trois-quarts, la plus lisible) réduite à ×0,165 (taille du chat), palette de 10 tons + reflet.
SOCKS = ("golden_socks_sheet", "socks", (338, 30, 554, 229), 0.165)
# Short en or massif (planche du développeur, 16/12/2026) : 2e vue de la 1re rangée (trois-quarts),
# ×0,2 (≈ 43 × 32 px, la taille du chat). Artefact du 2e labyrinthe visité (data/artifacts.lua).
GOLDEN_SHORT = ("golden_short_sheet", "golden_short", (356, 23, 572, 183), 0.2)
OUTLINE = (24, 16, 12, 255)


def reduce(im, target_h):
    palette = sorted({c[:3] for c in im.getdata() if c[3] > 0})
    def nearest(c):
        return min(palette, key=lambda p: sum((a - b) ** 2 for a, b in zip(c, p)))
    w, h = im.size
    sh = target_h - 2
    sw = max(1, round(w * sh / h))
    src = im.load()
    small = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    sp = small.load()
    bx, by = w / sw, h / sh
    for y in range(sh):
        for x in range(sw):
            acc = [0, 0, 0]; n = col = 0
            for yy in range(int(y * by), max(int(y * by) + 1, int((y + 1) * by))):
                for xx in range(int(x * bx), max(int(x * bx) + 1, int((x + 1) * bx))):
                    r, g, b, a = src[min(xx, w - 1), min(yy, h - 1)]
                    n += 1
                    if a > 0 and (r + g + b) > 90:   # ignore le contour noir d'origine
                        col += 1; acc[0] += r; acc[1] += g; acc[2] += b
            if n and col / n >= 0.34:
                sp[x, y] = nearest((acc[0] / col, acc[1] / col, acc[2] / col)) + (255,)
    out = Image.new("RGBA", (sw + 2, sh + 2), (0, 0, 0, 0))
    out.paste(small, (1, 1))
    op = out.load()
    W, H = out.size
    solid = [[op[x, y][3] > 0 for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if not solid[y][x]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and solid[ny][nx]:
                        op[x, y] = OUTLINE
                        break
    return out


if __name__ == "__main__":
    for src, name, h in ARTIFACTS:
        im = Image.open("_sources/artifacts/" + src + ".png").convert("RGBA")
        im = im.crop(im.getbbox())
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
    import sys
    sys.path.insert(0, "_sources/grass")
    sys.path.insert(0, "_sources/items")
    import make_grass as mg
    for src, name, box, scale in (SOCKS, GOLDEN_SHORT):
        sheet = Image.open("_sources/artifacts/" + src + ".png").convert("RGBA")
        im = mg.convert(sheet, {name: box}, scale, 10, [(255, 246, 190)])[name]
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
