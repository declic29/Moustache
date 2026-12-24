# _sources/market/make_market_icons.py — Icônes du marché (23/12/2026), dessinées par code en pixel art :
# cœur (une vie), boussole magique, carte magique. 26×26 chacune, contour sombre d'un pixel.
# (La fiole et le sablier reprennent assets/gfx/antidote_icon.png et hourglass_icon.png.)
# Usage (depuis la racine du projet) : python3 _sources/market/make_market_icons.py
import math
from PIL import Image, ImageDraw

S = 26
OUTLINE = (40, 20, 10, 255)


def outlined(layer):
    """Ajoute un contour sombre d'un pixel autour des pixels opaques."""
    src = layer.load()
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    o = out.load()
    w, h = layer.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                        o[x, y] = OUTLINE
                        break
            else:
                o[x, y] = src[x, y]
    return out


def heart():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    p = im.load()
    for y in range(S):
        for x in range(S):
            u, v = (x - 12.5) / 10.5, (12 - y) / 10.5
            if (u * u + v * v - 0.55) ** 3 - u * u * v ** 3 * 1.1 < 0:
                shade = 0.75 + 0.25 * (1 - (x + y) / (2 * S))
                p[x, y] = (int(225 * shade), int(45 * shade), int(55 * shade), 255)
    d = ImageDraw.Draw(im)
    d.rectangle((6, 7, 8, 9), fill=(255, 190, 190, 255))
    d.point((9, 7), fill=(255, 225, 225, 255))
    return outlined(im)


def compass():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((2, 2, 23, 23), fill=(215, 160, 45, 255))       # boîtier doré
    d.ellipse((4, 4, 21, 21), fill=(150, 95, 25, 255))
    d.ellipse((5, 5, 20, 20), fill=(245, 238, 215, 255))      # cadran
    for a in range(0, 360, 90):                                 # repères
        r = math.radians(a)
        d.point((12.5 + math.cos(r) * 6.5, 12.5 + math.sin(r) * 6.5), fill=(120, 90, 60, 255))
    d.polygon([(13, 6), (15, 13), (11, 13)], fill=(215, 40, 40, 255))   # aiguille rouge (nord)
    d.polygon([(12, 19), (10, 12), (14, 12)], fill=(60, 90, 170, 255))  # aiguille bleue
    d.rectangle((12, 12, 13, 13), fill=(240, 200, 80, 255))
    d.rectangle((11, 0, 14, 2), fill=(215, 160, 45, 255))     # anneau
    d.point((6, 6), fill=(255, 255, 255, 255))
    im = outlined(im)
    d = ImageDraw.Draw(im)
    for x, y in ((21, 3), (3, 20), (22, 18)):                   # étincelles magiques
        d.point((x, y), fill=(170, 220, 255, 255))
    return im


def magic_map():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(3, 6), (9, 4), (16, 6), (23, 4), (23, 20), (16, 22), (9, 20), (3, 22)], fill=(235, 210, 150, 255))
    d.polygon([(9, 4), (16, 6), (16, 22), (9, 20)], fill=(215, 185, 125, 255))  # pli du milieu
    d.line([(5, 17), (8, 12), (12, 14), (14, 10), (18, 12)], fill=(150, 60, 40, 255))  # chemin
    d.line([(19, 9), (21, 11)], fill=(200, 30, 30, 255))      # croix du trésor
    d.line([(21, 9), (19, 11)], fill=(200, 30, 30, 255))
    d.rectangle((5, 8, 7, 9), fill=(120, 150, 90, 255))
    im = outlined(im)
    d = ImageDraw.Draw(im)
    for x, y in ((1, 2), (24, 1), (24, 23), (12, 1)):          # lueur magique
        d.point((x, y), fill=(150, 210, 255, 255))
        if 0 < x < S - 1:
            d.point((x - 1, y), fill=(110, 170, 255, 180))
            d.point((x + 1, y), fill=(110, 170, 255, 180))
    return im


if __name__ == "__main__":
    sheet = Image.new("RGBA", (S * 3, S), (0, 0, 0, 0))
    for i, f in enumerate((heart, compass, magic_map)):
        sheet.paste(f(), (i * S, 0))
    sheet.save("assets/gfx/market_icons.png")
    sheet.resize((S * 3 * 8, S * 8), Image.NEAREST).save("/tmp/market_icons_big.png")
    print("market_icons", sheet.size)
