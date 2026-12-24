# _sources/splash/make_splash.py — Logo « Oxy Game » de l'écran d'ouverture (24/12/2026) : le disque du
# logo est découpé (le fond coloré de la photo disparaît), bord adouci → assets/gfx/splash_oxy_game.png
# Usage (depuis la racine du projet) : python3 _sources/splash/make_splash.py
import numpy as np
from PIL import Image

CX, CY, R = 249.5, 249.5, 191.0
im = Image.open("_sources/splash/oxy_game_original.jpg").convert("RGB")
a = np.array(im)
h, w = a.shape[:2]
yy, xx = np.mgrid[0:h, 0:w]
d = np.sqrt((xx - CX) ** 2 + (yy - CY) ** 2)
alpha = np.clip((R - d) + 0.5, 0, 1) * 255
out = np.dstack([a, alpha.astype(np.uint8)])
x0, y0 = int(CX - R - 2), int(CY - R - 2)
x1, y1 = int(CX + R + 3), int(CY + R + 3)
Image.fromarray(out, "RGBA").crop((x0, y0, x1, y1)).save("assets/gfx/splash_oxy_game.png")
print("splash", x1 - x0, y1 - y0)
