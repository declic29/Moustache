# _sources/waterfall/make_waterfall.py — Cascade animée (pixel art du développeur, 5 images 404×640).
# La scène est vue de côté : on garde le cœur de l'image (bouche de grotte, cascade, écume) et on la
# réduit à l'échelle du jeu pour la poser contre le mur du haut d'une salle, comme une cascade qui
# sort du mur. Usage (depuis la racine du projet) : python3 _sources/waterfall/make_waterfall.py
# Sortie : assets/gfx/waterfall.png (5 images côte à côte).
from PIL import Image

SRC = "_sources/waterfall/waterfall_spritesheet.png"
FRAMES = 5
CROP = (40, 150, 330, 640)   # zone gardée dans chaque image (x0, y0, x1, y1)
TARGET_W = 48                # largeur à l'écran : 3 cases
COLORS = 20

sheet = Image.open(SRC).convert("RGBA")
fw = sheet.width // FRAMES
frames = []
for i in range(FRAMES):
    f = sheet.crop((i * fw + CROP[0], CROP[1], i * fw + CROP[2], CROP[3]))
    w, h = f.size
    tw = TARGET_W
    th = round(h * tw / w)
    frames.append(f.resize((tw, th), Image.BOX))
# palette commune aux 5 images (pas de scintillement de couleurs d'une image à l'autre)
strip = Image.new("RGBA", (frames[0].width * FRAMES, frames[0].height))
for i, f in enumerate(frames):
    strip.paste(f, (i * f.width, 0))
rgb = strip.convert("RGB").quantize(colors=COLORS, method=Image.Quantize.MEDIANCUT).convert("RGBA")
alpha = strip.split()[3].point(lambda v: 255 if v >= 128 else 0)
rgb.putalpha(alpha)
# Bouche de grotte : voûte arrondie en haut, contour sombre (même masque pour les 5 images)
fw2, fh2 = frames[0].size
r = fw2 / 2
px = rgb.load()
OUTLINE = (12, 14, 30, 255)
def inside(x, y):
    if y >= r:
        return True
    dx, dy = x + 0.5 - r, y + 0.5 - r
    return dx * dx + dy * dy <= r * r
for i in range(FRAMES):
    for y in range(fh2):
        for x in range(fw2):
            X = i * fw2 + x
            if not inside(x, y):
                px[X, y] = (0, 0, 0, 0)
            elif not inside(x - 1, y) or not inside(x + 1, y) or not inside(x, y - 1) or x in (0, fw2 - 1):
                px[X, y] = OUTLINE
rgb.save("assets/gfx/waterfall.png")
print("cascade", rgb.size, "image", frames[0].size)
