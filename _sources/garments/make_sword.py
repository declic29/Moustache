# _sources/garments/make_sword.py — Épée lumineuse (planche « épée magique » du développeur,
# 18/12/2026), 5e équipement du Souterrain : le chat la tient à la main.
# Usage (depuis la racine du projet) : python3 _sources/garments/make_sword.py
# Sorties :
#   - assets/gfx/garment_sword.png : l'objet (1re vue « idle ») qui sort du coffre ;
#   - assets/gfx/cat_<anim>__sword.png : un calque par planche du chat : l'épée tenue droite (redessinée
#     en traits fins, la planche réduite à cette taille devient une plaque bleue illisible), la garde
#     au niveau de la patte avant (de face : côté droit de l'image ; de dos : côté gauche ; de profil :
#     devant le chat). La lueur bleue est une lumière du jeu (src/render/temple_renderer.lua), pas dessinée ici.
# La planche a un fond presque noir : retiré à la luminosité (> 60).
import sys
sys.path.insert(0, "_sources/garments")
import numpy as np
from PIL import Image
from make_short import SHEETS, W, H, is_fur

IDLE = (205, 70, 260, 195)       # 1re épée de la rangée « idle » (avec un peu de marge)
OUTLINE = (16, 22, 44)


def load():
    a = np.array(Image.open("_sources/garments/sword_sheet.png").convert("RGBA"))
    a[..., 3] = np.where(a[..., :3].max(axis=2) > 60, 255, 0)
    return Image.fromarray(a, "RGBA")


def shrink(sheet, box, h):
    im = sheet.crop(box)
    im = im.crop(im.getbbox())
    w = max(3, round(im.width * h / im.height))
    small = im.resize((w, h), Image.BOX)
    px = small.load()
    for y in range(small.height):
        for x in range(small.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 110 else (0, 0, 0, 0)
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    out.paste(small, (1, 1), small)
    op = out.load()
    ow, oh = out.size
    solid = [[op[x, y][3] > 0 for x in range(ow)] for y in range(oh)]
    for y in range(oh):
        for x in range(ow):
            if not solid[y][x] and any(0 <= x + dx < ow and 0 <= y + dy < oh and solid[y + dy][x + dx]
                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                op[x, y] = OUTLINE + (255,)
    return out


def layer(name, sword):
    src = Image.open("assets/gfx/cat_" + name + ".png").convert("RGBA")
    sp = src.load()
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    for f in range(src.width // W):
        x0 = f * W
        bottom = max(y for y in range(H) for x in range(W) if sp[x0 + x, y][3] > 0)
        row = bottom - 9  # hauteur des pattes avant
        xs = [x for x in range(W) if is_fur(sp[x0 + x, row])] or [W // 2]
        if name.endswith("down") or name.endswith("right"):
            hx = max(xs) + 1          # à droite de l'image
        else:
            hx = min(xs) - sword.width + 1
        grip = sword.height - 5       # la garde est à 5 px du bas de l'épée
        y = row - grip
        out.alpha_composite(sword, (x0 + hx, y))
    out.save("assets/gfx/cat_" + name + "__sword.png")


def held_sword():
    """Épée tenue, 5 × 16 : lame claire d'un pixel et demi, garde dorée, poignée, pommeau."""
    im = Image.new("RGBA", (5, 16), (0, 0, 0, 0))
    p = im.load()
    for y in range(0, 11):
        p[2, y] = (236, 248, 255, 255) if y > 0 else (200, 230, 255, 255)   # tranchant clair
        if 1 <= y <= 10:
            p[1, y] = (120, 180, 240, 255)                                   # plat bleuté
            p[3, y] = (60, 110, 200, 255)                                    # ombre bleue
    for x in range(5):
        p[x, 11] = (230, 176, 60, 255)                                       # garde dorée
    p[2, 11] = (90, 200, 255, 255)                                           # gemme
    for y in (12, 13, 14):
        p[2, y] = (110, 66, 40, 255)                                         # poignée
    p[2, 15] = (230, 176, 60, 255)                                           # pommeau
    out = Image.new("RGBA", (7, 18), (0, 0, 0, 0))
    out.paste(im, (1, 1), im)
    op = out.load()
    for y in range(18):
        for x in range(7):
            if op[x, y][3] == 0 and any(0 <= x + dx < 7 and 0 <= y + dy < 18 and op[x + dx, y + dy][3] == 255
                                        and op[x + dx, y + dy][:3] != OUTLINE
                                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                op[x, y] = OUTLINE + (200,)
    return out


if __name__ == "__main__":
    sheet = load()
    icon = shrink(sheet, IDLE, 24)
    icon.save("assets/gfx/garment_sword.png")
    print("objet", icon.size)
    sword = held_sword()
    print("épée tenue", sword.size)
    for n in SHEETS:
        layer(n, sword)
