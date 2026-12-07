# _sources/ui/make_pause_panel.py — Panneau du menu pause (illustration du développeur, 07/12/2026) :
# stèle de pierre dans la jungle (chapeau, torche, boussole) avec 6 cases orange = 6 boutons.
# Usage (depuis la racine du projet) : python3 _sources/ui/make_pause_panel.py
# Réduction ×0,25 en pixel art (48 couleurs, transparence nette) → assets/gfx/pause_panel.png ;
# les 6 cases sont repérées automatiquement (zones orange) → data/pause_panel_layout.lua.
import numpy as np
from PIL import Image
from scipy import ndimage

SCALE = 0.25

if __name__ == "__main__":
    src = Image.open("_sources/ui/pause_panel_source.png").convert("RGBA")
    w, h = round(src.width * SCALE), round(src.height * SCALE)
    small = src.resize((w, h), Image.BOX)
    a = np.array(small)
    alpha = a[..., 3] >= 128
    rgb = Image.fromarray(a[..., :3]).quantize(colors=48, method=Image.Quantize.MEDIANCUT).convert("RGB")
    out = np.dstack([np.array(rgb), np.where(alpha, 255, 0)]).astype(np.uint8)
    Image.fromarray(out, "RGBA").save("assets/gfx/pause_panel.png")
    # Cases : grandes zones orange (dans la source, pour la précision), ramenées à l'échelle
    s = np.array(src).astype(int)
    r, g, b = s[..., 0], s[..., 1], s[..., 2]
    orange = (r > 215) & (g > 140) & (g < 205) & (b < 120) & (s[..., 3] > 200)
    lab, n = ndimage.label(ndimage.binary_opening(orange, iterations=3))
    slots = []
    for sl in ndimage.find_objects(lab):
        hh, ww = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if ww > 400 and hh > 60:
            slots.append((sl[1].start, sl[0].start, ww, hh))
    slots.sort(key=lambda t: t[1])
    assert len(slots) == 6, slots
    with open("data/pause_panel_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/pause_panel_layout.lua — généré par _sources/ui/make_pause_panel.py (ne pas modifier à la main)\n")
        f.write("-- Cases du panneau de pause (pixels de assets/gfx/pause_panel.png), de haut en bas.\n")
        f.write("return {\n")
        for (x, y, ww, hh) in slots:
            f.write(f"  {{ x = {round(x * SCALE)}, y = {round(y * SCALE)}, w = {round(ww * SCALE)}, h = {round(hh * SCALE)} }},\n")
        f.write("}\n")
    print((w, h), [(round(x * SCALE), round(y * SCALE), round(ww * SCALE), round(hh * SCALE)) for x, y, ww, hh in slots])
