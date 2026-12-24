# _sources/android/make_icon.py — Icône de l'application Android (24/12/2026) : la tête de Moustache
# (portrait « neutral » du développeur) sur un rond vert jungle cerclé d'or.
# → android/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/icon.png (48 à 192 px), utilisé par
# .github/workflows/android.yml (icon-specifier « @mipmap/icon »).
# Usage (depuis la racine du projet) : python3 _sources/android/make_icon.py
import os
import numpy as np
from PIL import Image, ImageDraw

S = 768
cat = Image.open("_sources/portraits/neutral.png").convert("RGBA")
cat = cat.crop(cat.getbbox())
icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(icon)
d.ellipse((8, 8, S - 8, S - 8), fill=(214, 160, 52, 255))        # cercle doré
d.ellipse((40, 40, S - 40, S - 40), fill=(38, 92, 52, 255))       # fond vert jungle
d.ellipse((70, 70, S - 70, S - 110), fill=(58, 122, 66, 255))     # reflet
w = int(S * 0.78)
h = round(cat.height * w / cat.width)
cat = cat.resize((w, h), Image.LANCZOS)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).ellipse((40, 40, S - 40, S - 40), fill=255)
layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
layer.paste(cat, ((S - w) // 2, S - 40 - h + 30), cat)
layer.putalpha(Image.fromarray(np.minimum(np.array(layer.getchannel("A")), np.array(mask))))  # rogné au rond
icon.alpha_composite(layer)
for name, px in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
    os.makedirs(f"android/res/mipmap-{name}", exist_ok=True)
    icon.resize((px, px), Image.LANCZOS).save(f"android/res/mipmap-{name}/icon.png")
icon.resize((384, 384), Image.LANCZOS).save("/tmp/icon_preview.png")
print("icônes Android OK")
