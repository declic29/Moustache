# _sources/market/make_merchant.py — Marchand grenouille et son stand (planche du développeur, 24/12/2026)
# → assets/gfx/market_merchant.png : 12 images côte à côte, alignées sur le stand (bas et centre du
# comptoir, identique d'une image à l'autre), réduites à 90 %. Dessinées en filtrage linéaire (illustration).
# Usage (depuis la racine du projet) : python3 _sources/market/make_merchant.py
import numpy as np
from PIL import Image
from scipy import ndimage

SCALE = 0.9
sheet = Image.open("_sources/market/frog_merchant_sheet.png").convert("RGBA")
a = np.array(sheet)
mask = a[..., 3] > 20
lab, k = ndimage.label(ndimage.binary_dilation(mask, iterations=3))
sizes = ndimage.sum(mask, lab, range(1, k + 1))
big = [i + 1 for i in np.argsort(sizes)[::-1][:12]]
parts = []
for l in big:
    ys, xs = np.where((lab == l) & mask)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    base = xs[ys > y1 - 40]
    parts.append(dict(l=l, y0=y0, y1=y1, x0=x0, x1=x1, bx=(base.min() + base.max()) / 2))
# ordre de lecture : rangées puis colonnes
parts.sort(key=lambda p: (round(p["y1"] / 300), p["x0"]))
left = max(p["bx"] - p["x0"] for p in parts)
right = max(p["x1"] - p["bx"] for p in parts)
up = max(p["y1"] - p["y0"] for p in parts)
W, H = int(left + right + 4), int(up + 4)
frames = []
for p in parts:
    cell = np.zeros((H, W, 4), dtype=np.uint8)
    sub = a.copy()
    sub[lab != p["l"]] = 0
    crop = sub[p["y0"]:p["y1"] + 1, p["x0"]:p["x1"] + 1]
    ox = int(round(left - (p["bx"] - p["x0"]))) + 2
    oy = H - 2 - crop.shape[0]
    cell[oy:oy + crop.shape[0], ox:ox + crop.shape[1]] = crop
    frames.append(Image.fromarray(cell, "RGBA").resize((round(W * SCALE), round(H * SCALE)), Image.LANCZOS))
fw, fh = frames[0].size
out = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
for i, f in enumerate(frames):
    out.paste(f, (i * fw, 0))
out.save("assets/gfx/market_merchant.png")
print("market_merchant", len(frames), fw, fh)
