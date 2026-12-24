# _sources/windows/make_windows_art.py — Images de la version Windows (24/12/2026) :
#   tools/windows/moustache.ico      icône de l'application et de l'installateur : la tête de Moustache
#                                     sur un rond vert jungle cerclé d'or (comme l'icône Android) ;
#   tools/windows/welcome.bmp        image de gauche des pages « Bienvenue » et « Terminé » de
#                                     l'installateur (164×314) : logo Oxy Game sur fond étoilé ;
#   tools/windows/header.bmp         bandeau en haut à droite des autres pages (150×57).
# Usage (depuis la racine du projet) : python3 _sources/windows/make_windows_art.py
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "tools/windows/"

# --- icône -------------------------------------------------------------------------------------
S = 768
cat = Image.open("_sources/portraits/neutral.png").convert("RGBA")
cat = cat.crop(cat.getbbox())
icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(icon)
d.ellipse((8, 8, S - 8, S - 8), fill=(214, 160, 52, 255))
d.ellipse((40, 40, S - 40, S - 40), fill=(38, 92, 52, 255))
d.ellipse((70, 70, S - 70, S - 110), fill=(58, 122, 66, 255))
w = int(S * 0.78)
h = round(cat.height * w / cat.width)
cat = cat.resize((w, h), Image.LANCZOS)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).ellipse((40, 40, S - 40, S - 40), fill=255)
layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
layer.paste(cat, ((S - w) // 2, S - 40 - h + 30), cat)
layer.putalpha(Image.fromarray(np.minimum(np.array(layer.getchannel("A")), np.array(mask))))
icon.alpha_composite(layer)
icon.resize((256, 256), Image.LANCZOS).save(OUT + "moustache.ico",
    sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

# --- logo Oxy Game découpé en disque ---------------------------------------------------------------
CX, CY, R = 249.5, 249.5, 191.0
src = np.array(Image.open("_sources/windows/oxy_game_logo_original.jpg").convert("RGB"))
hh, ww = src.shape[:2]
yy, xx = np.mgrid[0:hh, 0:ww]
dist = np.sqrt((xx - CX) ** 2 + (yy - CY) ** 2)
alpha = (np.clip((R - dist) + 0.5, 0, 1) * 255).astype(np.uint8)
logo = Image.fromarray(np.dstack([src, alpha]), "RGBA").crop((int(CX - R - 2), int(CY - R - 2), int(CX + R + 3), int(CY + R + 3)))
NAVY = (16, 12, 44)


def starry(size, seed):
    """Fond bleu nuit dégradé semé d'étoiles, comme le fond du logo."""
    W, H = size
    bg = Image.new("RGB", size, NAVY)
    px = bg.load()
    for y in range(H):
        t = y / max(1, H - 1)
        c = (int(16 + 14 * t), int(12 + 8 * t), int(44 + 30 * t))
        for x in range(W):
            px[x, y] = c
    rnd = random.Random(seed)
    d = ImageDraw.Draw(bg)
    for _ in range(W * H // 260):
        x, y = rnd.randrange(W), rnd.randrange(H)
        b = rnd.randint(120, 255)
        d.point((x, y), fill=(b, b, min(255, b + 20)))
    for _ in range(W * H // 4000 + 2):  # quelques étoiles dorées en croix
        x, y = rnd.randrange(4, W - 4), rnd.randrange(4, H - 4)
        d.line((x - 2, y, x + 2, y), fill=(255, 210, 90))
        d.line((x, y - 2, x, y + 2), fill=(255, 210, 90))
    return bg


# page de bienvenue : logo en haut, tête de Moustache en bas
wel = starry((164, 314), 7)
lg = logo.resize((150, 150), Image.LANCZOS)
glow = Image.new("RGBA", (164, 314), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse((2, 14, 162, 174), fill=(120, 150, 255, 90))
glow = glow.filter(ImageFilter.GaussianBlur(6))
wel = wel.convert("RGBA")
wel.alpha_composite(glow)
wel.alpha_composite(lg, (7, 19))
head = icon.resize((110, 110), Image.LANCZOS)
wel.alpha_composite(head, (27, 192))
wel.convert("RGB").save(OUT + "welcome.bmp")

# bandeau des autres pages
hd = starry((150, 57), 3).convert("RGBA")
hd.alpha_composite(logo.resize((53, 53), Image.LANCZOS), (94, 2))
hd.alpha_composite(icon.resize((50, 50), Image.LANCZOS), (40, 4))
hd.convert("RGB").save(OUT + "header.bmp")
print("images Windows OK")
