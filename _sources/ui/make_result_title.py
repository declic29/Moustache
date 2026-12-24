"""Titres illustrés de l'écran de score (20/12/2026, images du développeur) : « Évasion réussie »
(result_title.png, 640 px de large) et « Mes trésors » (shelf_title.png, 480 px, au-dessus de l'étagère).
Fond blanc retiré depuis les bords (remplissage des pixels presque blancs reliés au bord ; le contour
noir du dessin protège l'intérieur), recadré, réduit."""
from PIL import Image
from collections import deque
import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
def make(sheet, out_name, W):
    src = Image.open(os.path.join(HERE, sheet)).convert("RGBA")
    w, h = src.size
    px = src.load()
    def whiteish(c): return c[0] > 225 and c[1] > 225 and c[2] > 225
    seen = bytearray(w * h)
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        i = y * w + x
        if seen[i]: continue
        seen[i] = 1
        if not whiteish(px[x, y]): continue
        px[x, y] = (255, 255, 255, 0)
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx]: q.append((nx, ny))
    # frange claire restante au bord du contour : pixels clairs voisins de la transparence → transparents
    for _ in range(2):
        clear = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = px[x, y]
                if c[3] and c[0] > 170 and c[1] > 170 and c[2] > 170:
                    if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        clear.append((x, y))
        for x, y in clear: px[x, y] = (255, 255, 255, 0)
    src = src.crop(src.getbbox())
    out = src.resize((W, round(src.height * W / src.width)), Image.LANCZOS)
    out.save(os.path.join(ROOT, "assets", "gfx", out_name))
    print(out.size)


make("result_title_sheet.png", "result_title.png", 640)
make("shelf_title_sheet.png", "shelf_title.png", 480)
