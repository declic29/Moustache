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
# Pelote de laine en or massif sur sa gamelle (planche du développeur, 17/12/2026) : 2e vue de la 4e
# rangée (sans étincelle), ×0,18 (42 × 40 px). Artefact du 1er labyrinthe visité (data/artifacts.lua),
# à la place des chaussettes ; les images des chaussettes et du short sont gardées.
GOLDEN_YARN = ("golden_yarn_sheet", "golden_yarn", (349, 760, 620, 1006), 0.18)
# Gamelle de poissons en or (planche du développeur, 17/12/2026) : 3e vue de la 1re rangée (sans
# étincelle), ×0,19 (46 × 34 px). Artefact du 2e labyrinthe visité. La planche a un fond brun opaque
# avec un halo : la gamelle est détourée en remplissant le fond depuis les bords, arrêté par son
# contour noir (fonction cutout).
GOLDEN_BOWL = ("golden_bowl_sheet", "golden_bowl", (650, 25, 890, 205), 0.19)
# Collier en or sur sa gamelle (planche du développeur, 17/12/2026) : 2e vue de la 1re rangée (sans
# étincelle), ×0,21 (47 × 43 px), détouré avec un seuil de contour plus bas (40) pour retirer l'ombre
# brune entre le collier et la gamelle. Artefact du 3e labyrinthe visité.
GOLDEN_COLLAR = ("golden_collar_sheet", "golden_collar", (340, 15, 580, 225), 0.21, 40)
# Souris mécanique en or sur sa gamelle (planche du développeur, 17/12/2026) : 3e vue de la 2e rangée
# (profil, sans étincelle), ×0,20 (44 × 43 px), seuil de contour 40. Artefact du 4e labyrinthe visité.
GOLDEN_MOUSE = ("golden_mouse_sheet", "golden_mouse", (645, 255, 895, 475), 0.20, 40)
# Arbre à chat en or (planche du développeur, 17/12/2026) : 4e vue de la 1re rangée, ×0,21
# (36 × 52 px), seuil de contour 60 (à 40, le remplissage du fond passe par les contours plus clairs du
# poteau). Artefact du 5e labyrinthe visité.
GOLDEN_CAT_TREE = ("golden_cat_tree_sheet", "golden_cat_tree", (990, 5, 1180, 255), 0.21, 60)
# Maneki-neko chromé sur son socle noir (planche du développeur, 18/12/2026) : 1re vue de face, ×0,22.
# Artefact du 1er donjon visité du Souterrain. Fond noir pur ET socle noir : le fond est retiré en
# partant des bords sur le noir pur (cutout_black), puis le bas (socle) est rebouché rangée par rangée.
SILVER_MANEKI = ("silver_maneki_sheet", "silver_maneki", (95, 0, 305, 235), 0.22)
# Chat égyptien d'argent sur socle noir (planche du développeur, 18/12/2026) : 1re vue de face, ×0,22.
# Artefact du 2e donjon visité du Souterrain. Même détourage que le maneki-neko.
SILVER_EGYPT_CAT = ("silver_egypt_cat_sheet", "silver_egypt_cat", (100, 0, 285, 250), 0.22)
# Chat d'argent endormi sur son socle (planche du développeur, 18/12/2026) : 2e vue de la 3e rangée (de
# trois quarts : la vue de face devient illisible à cette taille), ×0,19. Artefact du 3e donjon visité
# du Souterrain. Même détourage que le maneki-neko.
SILVER_SLEEPING_CAT = ("silver_sleeping_cat_sheet", "silver_sleeping_cat", (445, 530, 705, 730), 0.19)
# Chat érudit d'argent dans son fauteuil (planche du développeur, 19/12/2026) : dernière vue (de trois
# quarts : lunettes, livre et nœud lisibles), ×0,21. Artefact du 4e donjon visité du Souterrain.
SILVER_SCHOLAR_CAT = ("silver_scholar_cat_sheet", "silver_scholar_cat", (1250, 775, 1450, 1000), 0.21)
# Chat surfeur d'argent (planche du développeur, 19/12/2026) : 1re vue (de face), ×0,195.
# Artefact du 5e donjon visité du Souterrain.
SILVER_SURFER_CAT = ("silver_surfer_cat_sheet", "silver_surfer_cat", (80, 10, 290, 250), 0.195)
# Coussin royal rouge et or pour chat (planche du développeur, 21/12/2026) : 1re vue (trois quarts, gros
# diamant au milieu), ×0,15. Artefact du 1er temple visité de l'Égypte. Fond noir pur : retiré en partant
# des bords (cutout_black), sans reboucher le bas (pas de socle noir : on garde le vide entre les
# glands et le pied doré).
ROYAL_CUSHION = ("royal_cushion_sheet", "royal_cushion", (42, 35, 341, 230), 0.15)
# Poisson de cristal sur ressort (planche « jouets félins en cristal » du développeur, 21/12/2026 : boule,
# poisson, souris et plume, 4 vues chacun) : 1re vue du poisson (profil), ×0,21. Artefact du 2e temple
# visité de l'Égypte. Même détourage et même réduction que le coussin.
CRYSTAL_FISH = ("crystal_toys_sheet", "crystal_fish", (475, 19, 678, 253), 0.21)
# Chat égyptien en cristal sur socle noir et or (planche du développeur, 21/12/2026) : 1re vue (de face),
# ×0,21. Artefact du 3e temple visité de l'Égypte. Le socle noir touche le fond noir : comme les
# artefacts d'argent du Souterrain, le bas est rebouché rangée par rangée (cutout_black, base_rows).
CRYSTAL_EGYPT_CAT = ("crystal_egypt_cat_sheet", "crystal_egypt_cat", (92, 7, 282, 255), 0.21)
# Souris mécanique en cristal sur socle noir et or (planche du développeur, 21/12/2026) : 3e vue de la 1re
# rangée (trois quarts : œil rouge, clé et queue lisibles), ×0,2. Artefact du 4e temple visité de
# l'Égypte. Même détourage que le chat de cristal (socle rebouché).
CRYSTAL_MOUSE = ("crystal_mouse_sheet", "crystal_mouse", (851, 20, 1083, 258), 0.2)
# Gamelle de cristal pleine de croquettes, sur socle noir et or (planche du développeur, 21/12/2026) :
# 1re vue, ×0,19. Artefact du 5e temple visité de l'Égypte. Même détourage que le chat de cristal.
CRYSTAL_BOWL = ("crystal_bowl_sheet", "crystal_bowl", (74, 13, 319, 252), 0.19)


def cutout_black(sheet, box, base_rows=0.3):
    import numpy as np
    from scipy import ndimage
    a = np.array(sheet.convert("RGBA").crop(box))
    lum = a[..., :3].astype(int).max(axis=2)
    lab, _ = ndimage.label(lum < 22)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    keep = ~np.isin(lab, list(border))
    h = keep.shape[0]
    ys = np.nonzero(keep.any(axis=1))[0]
    top, bottom = ys.min(), ys.max()
    for y in range(int(bottom - (bottom - top) * base_rows), bottom + 1):
        xs = np.nonzero(keep[y])[0]
        if len(xs):
            keep[y, xs.min():xs.max() + 1] = True
    a[..., 3] = np.where(keep, 255, 0)
    im = Image.fromarray(a, "RGBA")
    return im.crop(im.getbbox())
OUTLINE = (24, 16, 12, 255)


def cutout(sheet, box, dark=60):
    # dark : luminosité sous laquelle un pixel compte comme contour (le remplissage du fond s'y arrête)
    from collections import deque
    im = sheet.convert("RGB").crop(box)
    w, h = im.size
    px = im.load()
    wall = [[sum(px[x, y]) / 3 < dark for x in range(w)] for y in range(h)]
    bg = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        q.extend(((x, 0), (x, h - 1)))
    for y in range(h):
        q.extend(((0, y), (w - 1, y)))
    seeds = [(x, y) for x, y in q if not wall[y][x]]
    q = deque(seeds)
    for x, y in seeds:
        bg[y][x] = True
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and not wall[ny][nx]:
                bg[ny][nx] = True
                q.append((nx, ny))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            if not bg[y][x]:
                op[x, y] = px[x, y] + (255,)
    return out.crop(out.getbbox())


def soft_reduce(cut, scale, colors=16):
    """Réduction douce (moyenne des pixels, contour noir compris), couleurs un peu ravivées, palette de
    16 tons, contour sombre ajouté (coussin royal, 21/12/2026 : avec la réduction des autres artefacts,
    les replis rouges viraient au noir et l'or au brun)."""
    import numpy as np
    from PIL import ImageEnhance
    a = np.array(cut).astype(float)
    w, h = round(cut.width * scale), round(cut.height * scale)
    prem = Image.fromarray((a[..., :3] * a[..., 3:4] / 255).astype(np.uint8))
    rgb = np.array(prem.resize((w, h), Image.BOX)).astype(float)
    alpha = np.array(Image.fromarray(a[..., 3].astype(np.uint8)).resize((w, h), Image.BOX)).astype(float)
    m = alpha >= 128
    col = np.where(m[..., None], np.clip(rgb / np.maximum(alpha[..., None] / 255, 1e-3), 0, 255), 0)
    small = Image.fromarray(col.astype(np.uint8))
    small = ImageEnhance.Contrast(ImageEnhance.Color(small).enhance(1.35)).enhance(1.12)
    q = np.array(small.quantize(colors=colors, method=Image.Quantize.MEDIANCUT).convert("RGB"))
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            if m[y, x]:
                op[x + 1, y + 1] = tuple(int(v) for v in q[y, x]) + (255,)
    W, H = out.size
    solid = [[op[x, y][3] > 0 for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if not solid[y][x] and any(0 <= x + dx < W and 0 <= y + dy < H and solid[y + dy][x + dx]
                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                op[x, y] = OUTLINE
    return out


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
    for src, name, box, scale in (SOCKS, GOLDEN_SHORT, GOLDEN_YARN):
        sheet = Image.open("_sources/artifacts/" + src + ".png").convert("RGBA")
        im = mg.convert(sheet, {name: box}, scale, 10, [(255, 246, 190)])[name]
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
    for src, name, box, scale, dark in (GOLDEN_BOWL + (60,), GOLDEN_COLLAR, GOLDEN_MOUSE, GOLDEN_CAT_TREE):
        cut = cutout(Image.open("_sources/artifacts/" + src + ".png"), box, dark)
        im = mg.convert(cut, {name: (0, 0, cut.width, cut.height)}, scale, 10, [(255, 246, 190)])[name]
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
    for src, name, box, scale in (SILVER_MANEKI, SILVER_EGYPT_CAT, SILVER_SLEEPING_CAT, SILVER_SCHOLAR_CAT,
                                  SILVER_SURFER_CAT):
        cut = cutout_black(Image.open("_sources/artifacts/" + src + ".png"), box)
        im = mg.convert(cut, {name: (0, 0, cut.width, cut.height)}, scale, 12,
                        [(255, 214, 80), (220, 40, 40), (60, 110, 220)])[name]
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
    for src, name, box, scale in (ROYAL_CUSHION, CRYSTAL_FISH):
        cut = cutout_black(Image.open("_sources/artifacts/" + src + ".png"), box, base_rows=0)
        im = soft_reduce(cut, scale)
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
    for src, name, box, scale in (CRYSTAL_EGYPT_CAT, CRYSTAL_MOUSE, CRYSTAL_BOWL):
        cut = cutout_black(Image.open("_sources/artifacts/" + src + ".png"), box, base_rows=0.22)
        im = soft_reduce(cut, scale)
        im.save("assets/gfx/artifact_" + name + ".png")
        print(name, im.size)
