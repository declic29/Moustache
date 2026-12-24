# _sources/pyramid/make_pyramid_sprites.py — Sprites du niveau de la pyramide (planches du développeur,
# 23/12/2026), réduits en douceur (soft_reduce des artefacts) à l'échelle du chat.
#   - rambarde d'escalier dorée à main courante de cristal : 1re image de la planche (pente douce) ;
#     posée bout à bout le long de l'escalier (un pommeau de diamant à chaque raccord) ;
#   - coffre félin précieux : 16 images (4 × 4) : 1 fermé, 2 à 12 il s'ouvre et brille, 13 à 16 il se
#     referme (pas utilisées) ;
#   - levier doré au diamant : 40 images (8 × 5) : rangées 1-2 il s'abaisse, 3 il remonte, 4 il brille,
#     5 il attend en haut ;
#   - sceptre patte de chat : 15 images (5 × 3) en grand (il sort du coffre et tourne) et la 1re en petit
#     (dans la main du chat).
# Chaque case est découpée dans un cadre fixe (même place d'une image à l'autre).
# Usage (depuis la racine du projet) : python3 _sources/pyramid/make_pyramid_sprites.py
# Sorties : assets/gfx/pyramid_*.png et data/pyramid_sprites.lua (tailles des cases).
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
sys.path.insert(0, "_sources/artifacts")
import numpy as np
from PIL import Image
from make_artifacts import soft_reduce

OUT = "assets/gfx/"


def alpha_cut(sheet, box):
    """Recadre et nettoie la transparence (fond clair presque transparent → 0)."""
    a = np.array(sheet.crop(box).convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] > 40, a[..., 3], 0)
    return Image.fromarray(a, "RGBA")


def strip(name, sheet, cols, rows, scale, inset=4, count=None):
    W, H = sheet.size
    cw0, ch0 = W / cols, H / rows
    ims = []
    for r in range(rows):
        for c in range(cols):
            if count and len(ims) >= count:
                break
            box = (int(c * cw0) + inset, int(r * ch0) + inset, int((c + 1) * cw0) - inset, int((r + 1) * ch0) - inset)
            ims.append(soft_reduce(alpha_cut(sheet, box), scale))
    cw = max(i.width for i in ims)
    ch = max(i.height for i in ims)
    out = Image.new("RGBA", (cw * len(ims), ch), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        out.paste(im, (i * cw, ch - im.height), im)
    out.save(OUT + name + ".png")
    print(name, len(ims), cw, ch)
    return cw, ch, len(ims)


def strip_by_parts(name, sheet, cols, rows, scale, margin=60):
    """23/12/2026 : planche des leviers dont les images débordent de leur case (pommeau coupé ou pommeau
    de la voisine) : chaque morceau détouré de la planche est rendu à la case qui contient son centre,
    et la case est élargie d'une marge identique pour toutes les images (le socle reste à la même place)."""
    from scipy import ndimage
    a = np.array(sheet.convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] > 40, a[..., 3], 0)
    H, W = a.shape[:2]
    lab, k = ndimage.label(a[..., 3] > 0, structure=np.ones((3, 3)))
    centers = ndimage.center_of_mass(np.ones_like(lab), lab, range(1, k + 1))
    cw0, ch0 = W / cols, H / rows
    owner = np.zeros(k + 1, dtype=int)
    for i, (cy, cx) in enumerate(centers):
        owner[i + 1] = int(cy // ch0) * cols + int(cx // cw0)
    ims = []
    for r in range(rows):
        for c in range(cols):
            idx = r * cols + c
            keep = (lab > 0) & (owner[lab] == idx)
            b = a.copy()
            b[~keep] = 0
            x0, x1 = int(c * cw0) - margin, int((c + 1) * cw0) + margin
            y0, y1 = int(r * ch0) - margin // 2, int((r + 1) * ch0) + 4
            pad = np.zeros((H + 2 * margin, W + 2 * margin, 4), dtype=np.uint8)
            pad[margin:margin + H, margin:margin + W] = b
            cell = Image.fromarray(pad[y0 + margin:y1 + margin, x0 + margin:x1 + margin], "RGBA")
            ims.append(soft_reduce(cell, scale))
    cw = max(i.width for i in ims)
    ch = max(i.height for i in ims)
    out = Image.new("RGBA", (cw * len(ims), ch), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        out.paste(im, (i * cw, ch - im.height), im)
    out.save(OUT + name + ".png")
    print(name, len(ims), cw, ch)
    return cw, ch, len(ims)


def keep_main_part(name, lay):
    """23/12/2026 : certaines cases de la planche des leviers débordent sur la voisine (pommeau en trop) :
    dans chaque image, on ne garde que le plus grand morceau (et ce qui le touche presque)."""
    import numpy as np
    from scipy import ndimage
    w, h, n = lay
    a = np.array(Image.open(OUT + name + ".png").convert("RGBA"))
    for i in range(n):
        cell = a[:, i * w:(i + 1) * w]
        mask = cell[:, :, 3] > 0
        lab, k = ndimage.label(ndimage.binary_dilation(mask, iterations=1))
        if k > 1:
            sizes = ndimage.sum(mask, lab, range(1, k + 1))
            main = 1 + int(np.argmax(sizes))
            cell[(lab != main) & mask] = 0
    Image.fromarray(a).save(OUT + name + ".png")


if __name__ == "__main__":
    layout = {}
    rail = Image.open("_sources/pyramid/stairs_rail_sheet.png")
    im = soft_reduce(alpha_cut(rail, (8, 238, 262, 506)), 0.13)
    im.save(OUT + "pyramid_rail.png")
    layout["rail"] = (im.width, im.height, 1)
    print("pyramid_rail", im.size)
    layout["chest"] = strip("pyramid_chest", Image.open("_sources/pyramid/cat_chest_sheet.png"), 4, 4, 0.11)
    layout["lever"] = strip_by_parts("pyramid_lever", Image.open("_sources/pyramid/lever_sheet.png"), 8, 5, 0.12)
    sc = Image.open("_sources/pyramid/scepter_sheet.png")
    layout["scepter"] = strip("pyramid_scepter", sc, 5, 3, 0.1)
    layout["scepter_small"] = strip("pyramid_scepter_small", sc, 5, 3, 0.06, count=1)
    with open("data/pyramid_sprites.lua", "w", encoding="utf-8") as f:
        f.write("-- data/pyramid_sprites.lua — généré par _sources/pyramid/make_pyramid_sprites.py : ne pas modifier.\n")
        f.write("-- Pour chaque planche : largeur et hauteur d'une case, nombre d'images (une seule rangée).\n")
        f.write("return {\n")
        for k, (w, h, n) in layout.items():
            f.write("  %s = { w = %d, h = %d, frames = %d },\n" % (k, w, h, n))
        f.write("}\n")
